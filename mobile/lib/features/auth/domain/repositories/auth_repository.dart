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
}
