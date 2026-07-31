import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';

/// Thin wrapper around the `firebase_auth` package. Translates Firebase's
/// own exception type into our [ServerException] so the repository layer
/// (and everything above it) never needs to know `firebase_auth` exists —
/// see AuthRepositoryImpl, the only caller of this class.
class FirebaseAuthDatasource {
  FirebaseAuthDatasource(this._auth);

  final fb.FirebaseAuth _auth;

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
      return (await _toAppUser(credential.user))!;
    } on fb.FirebaseAuthException catch (e) {
      throw ServerException(_messageFor(e));
    }
  }

  Future<void> signOut() => _auth.signOut();

  Future<AppUser?> _toAppUser(fb.User? user) async {
    if (user == null) return null;
    // `true` forces a refresh so a just-granted role (via setUserRole) is
    // picked up without requiring the user to sign out/in again.
    final tokenResult = await user.getIdTokenResult(true);
    return AppUser(
      uid: user.uid,
      email: user.email,
      role: AppRole.fromClaim(tokenResult.claims?['role']),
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
