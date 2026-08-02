import '../../../../core/utils/result.dart';
import '../entities/app_user.dart';

abstract class AuthRepository {
  /// Emits the current [AppUser], or `null` when signed out. The first
  /// event may take a moment to arrive while Firebase restores a persisted
  /// session — the UI should show a splash/loading state until then (see
  /// [AsyncValue.isLoading] on `authStateProvider`).
  Stream<AppUser?> authStateChanges();

  Future<Result<AppUser>> signInWithEmail({
    required String email,
    required String password,
  });

  /// Creates the Firebase Auth account. Provisioning of the corresponding
  /// `players/{uid}` doc (with default role `player`) happens server-side
  /// via the `onUserCreate` Cloud Function, not here.
  Future<Result<AppUser>> signUpWithEmail({
    required String email,
    required String password,
  });

  Future<void> signOut();

  /// Emails a 6-digit sign-in code to an existing account. Alternative
  /// to password sign-in, not a signup path — errors if no account
  /// exists for [email].
  Future<Result<void>> requestOtp(String email);

  /// Verifies a code from [requestOtp] and, if correct, signs in.
  Future<Result<AppUser>> verifyOtpAndSignIn({
    required String email,
    required String code,
  });

  /// Re-sends the verification email to the signed-in user.
  Future<Result<void>> resendVerificationEmail();

  /// Refreshes the signed-in user's cached auth state (notably
  /// `emailVerified`) from the server and returns the fresh value
  /// directly — see FirebaseAuthDatasource.reloadCurrentUser's doc for
  /// why callers needing the up-to-date value right away should use
  /// this return value rather than re-reading [authStateChanges].
  Future<AppUser?> reloadUser();
}
