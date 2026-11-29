class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, List<String>> errors;
  final bool isNetwork;

  const ApiException(
    this.message, {
    this.statusCode,
    this.errors = const {},
    this.isNetwork = false,
  });

  factory ApiException.network([
    String message = 'Tidak ada koneksi internet. Data disimpan secara lokal.',
  ]) =>
      ApiException(message, isNetwork: true);

  bool get isUnauthorized => statusCode == 401;

  static bool looksLikeTooLargeMessage(String raw) {
    final lower = raw.toLowerCase();
    return lower.contains('post data is too large') ||
        lower.contains('post is too large') ||
        lower.contains('request entity too large') ||
        lower.contains('payload too large') ||
        lower.contains('content too large') ||
        lower.contains('upload_max_filesize') ||
        lower.contains('post_max_size') ||
        lower.contains('exceeds the maximum size') ||
        lower.contains('terlalu besar');
  }

  bool get isPayloadTooLarge =>
      statusCode == 413 || looksLikeTooLargeMessage(message);

  /// `true` bila kegagalan bersifat sementara (putus sinyal, timeout, rate limit, atau server 5xx).
  bool get isRetryable =>
      isNetwork || statusCode == 429 || (statusCode != null && statusCode! >= 500);

  @override
  String toString() => message;
}
