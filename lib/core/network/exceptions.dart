/// 网络/服务层统一异常
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType(message: $message, cause: $cause)';
}

class NetworkException extends AppException {
  const NetworkException(super.message, {super.cause});
}

class TimeoutException extends AppException {
  const TimeoutException(super.message, {super.cause});
}

class ApiException extends AppException {
  const ApiException(super.message, {this.statusCode, super.cause});

  final int? statusCode;
}

