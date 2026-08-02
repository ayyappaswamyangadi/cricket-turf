import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/result.dart';
import '../../data/datasources/firebase_auth_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    FirebaseAuthDatasource(fb.FirebaseAuth.instance, FirebaseFunctions.instance),
  );
});

/// The single source of truth for "who is signed in, with what role" — the
/// router's redirect logic and every role-gated widget watch this (via
/// [currentRoleProvider]/[isSignedInProvider] below) rather than talking to
/// Firebase directly.
final authStateProvider = StreamProvider<AppUser?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final currentRoleProvider = Provider<AppRole?>((ref) {
  return ref.watch(authStateProvider).valueOrNull?.role;
});

final isSignedInProvider = Provider<bool>((ref) {
  return ref.watch(authStateProvider).valueOrNull != null;
});

/// Backs the login/signup screens: holds submission loading/error state so
/// the form can disable its button and show an error banner without each
/// screen re-implementing that bookkeeping.
class AuthController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<bool> signIn(String email, String password) => _run(
    () => ref
        .read(authRepositoryProvider)
        .signInWithEmail(email: email, password: password),
  );

  Future<bool> signUp(String email, String password) => _run(
    () => ref
        .read(authRepositoryProvider)
        .signUpWithEmail(email: email, password: password),
  );

  Future<void> signOut() => ref.read(authRepositoryProvider).signOut();

  Future<bool> requestOtp(String email) async {
    state = const AsyncLoading();
    final result = await ref.read(authRepositoryProvider).requestOtp(email);
    return result.when(
      ok: (_) {
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }

  Future<bool> verifyOtp(String email, String code) => _run(
    () => ref
        .read(authRepositoryProvider)
        .verifyOtpAndSignIn(email: email, code: code),
  );

  Future<bool> _run(Future<Result<AppUser>> Function() action) async {
    state = const AsyncLoading();
    final result = await action();
    return result.when(
      ok: (_) {
        state = const AsyncData(null);
        return true;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      },
    );
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, void>(
  AuthController.new,
);
