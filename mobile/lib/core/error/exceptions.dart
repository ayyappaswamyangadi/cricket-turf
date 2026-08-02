/// Thrown by datasources; repositories catch these and map them to a
/// [Failure] rather than letting them escape to UI code.
class ServerException implements Exception {
  const ServerException(this.message);

  final String message;

  @override
  String toString() => 'ServerException: $message';
}

class CacheException implements Exception {
  const CacheException(this.message);

  final String message;
}

/// Thrown by [PlayerRemoteDatasource.claimUsername] specifically when the
/// requested username is already reserved — a distinct type so the
/// repository/UI can branch on it (offer suggestions) rather than showing
/// a generic error.
class UsernameTakenException extends ServerException {
  const UsernameTakenException(this.username) : super('Username already taken.');

  final String username;
}
