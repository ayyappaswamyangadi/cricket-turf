import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/utils/result.dart';
import 'package:mobile/features/auth/domain/entities/app_role.dart';
import 'package:mobile/features/auth/domain/entities/app_user.dart';
import 'package:mobile/features/auth/domain/repositories/auth_repository.dart';

/// In-memory [AuthRepository] for widget/provider tests so they never touch
/// real Firebase (which isn't initialized in the test environment — there
/// is no `google-services.json`/emulator wired up here). Override
/// `authRepositoryProvider` with an instance of this in any test that
/// pumps a widget tree touching auth state.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AppUser? initialUser}) : _user = initialUser;

  AppUser? _user;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _user;
  }

  @override
  Future<Result<AppUser>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (password.isEmpty) {
      return const Result.err(AuthFailure('Incorrect email or password.'));
    }
    final user = AppUser(
      uid: 'fake-uid',
      email: email,
      role: _user?.role ?? AppRole.player,
      emailVerified: true,
    );
    _user = user;
    return Result.ok(user);
  }

  @override
  Future<Result<AppUser>> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    final user = AppUser(
      uid: 'fake-uid',
      email: email,
      role: AppRole.player,
      emailVerified: true,
    );
    _user = user;
    return Result.ok(user);
  }

  @override
  Future<void> signOut() async {
    _user = null;
  }

  @override
  Future<Result<void>> requestOtp(String email) async => const Result.ok(null);

  @override
  Future<Result<AppUser>> verifyOtpAndSignIn({
    required String email,
    required String code,
  }) async {
    final user = AppUser(
      uid: 'fake-uid',
      email: email,
      role: _user?.role ?? AppRole.player,
      emailVerified: true,
    );
    _user = user;
    return Result.ok(user);
  }

  @override
  Future<Result<void>> resendVerificationEmail() async => const Result.ok(null);

  @override
  Future<AppUser?> reloadUser() async => _user;
}
