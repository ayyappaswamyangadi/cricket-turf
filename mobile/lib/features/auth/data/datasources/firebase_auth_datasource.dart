import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';

/// Thin wrapper around the `firebase_auth` package. Translates Firebase's
/// own exception type into our [ServerException] so the repository layer
/// (and everything above it) never needs to know `firebase_auth` exists —
/// see AuthRepositoryImpl, the only caller of this class.
class FirebaseAuthDatasource {
  FirebaseAuthDatasource(this._auth, this._functions);

  final fb.FirebaseAuth _auth;
  final FirebaseFunctions _functions;

  Stream<AppUser?> authStateChanges() {
    return _auth.authStateChanges().asyncMap(_toAppUser);
  }

  Future<AppUser> signInWithEmail(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return (await _toAppUser(credential.user))!;
    } on fb.FirebaseAuthException catch (e) {
      throw ServerException(_messageFor(e));
    }
  }

  Future<AppUser> signUpWithEmail(String email, String password) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      // Fire-and-forget-ish: the account exists either way, and the
      // verify-email screen has its own "resend" action if this fails
      // (flaky network right after signup, say).
      await credential.user?.sendEmailVerification();
      return (await _toAppUser(credential.user))!;
    } on fb.FirebaseAuthException catch (e) {
      throw ServerException(_messageFor(e));
    }
  }

  Future<void> resendVerificationEmail() async {
    try {
      await _auth.currentUser?.sendEmailVerification();
    } on fb.FirebaseAuthException catch (e) {
      throw ServerException(_messageFor(e));
    }
  }

  /// Refreshes the cached [fb.User]'s fields (notably `emailVerified`)
  /// from the server — Firebase doesn't push this automatically when the
  /// user clicks the verification link elsewhere, so the "I've verified"
  /// button on the verify-email screen calls this before re-checking.
  /// Returns the freshly-reloaded user directly (rather than making the
  /// caller re-read authStateChanges()) — that stream needs to be
  /// separately invalidated to resubscribe, which doesn't happen
  /// synchronously, so reading it again right away would just race the
  /// resubscription and see the stale pre-reload value.
  Future<AppUser?> reloadCurrentUser() async {
    await _auth.currentUser?.reload();
    return _toAppUser(_auth.currentUser);
  }

  Future<void> signOut() => _auth.signOut();

  /// Triggers the requestOtp Cloud Function, which emails a 6-digit code
  /// to an *existing* account (not a signup path) — see that function's
  /// doc for why it can't just be done client-side.
  Future<void> requestOtp(String email) async {
    try {
      await _functions.httpsCallable('requestOtp').call({'email': email});
    } on FirebaseFunctionsException catch (e) {
      throw ServerException(e.message ?? 'Failed to send the code.');
    }
  }

  /// Exchanges a code for a signed-in session: verifyOtp checks it
  /// server-side and mints a custom token, which is the only way a
  /// Cloud Function can hand a client a real Firebase Auth session.
  Future<AppUser> verifyOtpAndSignIn(String email, String code) async {
    try {
      final result = await _functions.httpsCallable('verifyOtp').call({
        'email': email,
        'code': code,
      });
      final data = result.data as Map<Object?, Object?>;
      final token = data['token'] as String;
      final credential = await _auth.signInWithCustomToken(token);
      return (await _toAppUser(credential.user))!;
    } on FirebaseFunctionsException catch (e) {
      throw ServerException(e.message ?? 'Incorrect or expired code.');
    }
  }

  Future<AppUser?> _toAppUser(fb.User? user) async {
    if (user == null) return null;
    // `true` forces a refresh so a just-granted role (via setUserRole) is
    // picked up without requiring the user to sign out/in again.
    final tokenResult = await user.getIdTokenResult(true);
    return AppUser(
      uid: user.uid,
      email: user.email,
      role: AppRole.fromClaim(tokenResult.claims?['role']),
      emailVerified: user.emailVerified,
    );
  }

  String _messageFor(fb.FirebaseAuthException e) {
    return switch (e.code) {
      'user-not-found' || 'wrong-password' || 'invalid-credential' =>
        'Incorrect email or password.',
      'email-already-in-use' => 'An account with this email already exists.',
      'weak-password' => 'Password is too weak — use at least 6 characters.',
      'invalid-email' => 'That email address looks invalid.',
      _ => e.message ?? 'Something went wrong. Please try again.',
    };
  }
}
