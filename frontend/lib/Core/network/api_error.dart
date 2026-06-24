class ApiError {
  final String message;
  final int? statusCode;
  final String? code;
  final List<dynamic> details;
  final bool networkError;

  ApiError({
    required this.message,
    this.statusCode,
    this.code,
    this.details = const [],
    this.networkError = false,
  });

  @override
  String toString() {
    return message;
  }
}
