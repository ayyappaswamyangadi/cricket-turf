import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/firebase_auth_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._datasource);

  final FirebaseAuthDatasource _datasource;

  @override
  Stream<AppUser?> authStateChanges() => _datasource.authStateChanges();

  @override
  Future<Result<AppUser>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final user = await _datasource.signInWithEmail(email, password);
      return Result.ok(user);
    } on ServerException catch (e) {
      return Result.err(AuthFailure(e.message));
    }
  }

  @override
  Future<Result<AppUser>> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final user = await _datasource.signUpWithEmail(email, password);
      return Result.ok(user);
    } on ServerException catch (e) {
      return Result.err(AuthFailure(e.message));
    }
  }

  @override
  Future<void> signOut() => _datasource.signOut();
}
