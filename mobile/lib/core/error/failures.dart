/// Sealed hierarchy of expected failure cases, returned via [Result] instead
/// of thrown, so repository callers must consciously handle the error case.
sealed class Failure {
  const Failure(this.message);

  final String message;
}

final class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'No internet connection']);
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'Requested data was not found']);
}

final class PermissionFailure extends Failure {
  const PermissionFailure([
    super.message = 'You do not have permission to do this',
  ]);
}

final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

final class ScoringRuleFailure extends Failure {
  const ScoringRuleFailure(super.message);
}

final class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

final class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'Something went wrong']);
}
