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
