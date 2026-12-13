import 'package:dio/dio.dart';

import 'config.dart';

/// Thrown for any failed backend interaction. [message] is a user-friendly
/// (Bahasa Indonesia) message; [fieldErrors] maps backend validation fields
/// to the list of messages returned for that field.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
  });

  /// HTTP status code when the failure came from the server (may be null for
  /// connectivity/timeout failures).
  final int? statusCode;

  final String message;

  /// Validation errors keyed by field name, e.g. `{'email': ['...']}`.
  final Map<String, List<String>> fieldErrors;

  bool get isUnauthorized => statusCode == 401;

  bool get isForbidden => statusCode == 403;

  bool get isNotFound => statusCode == 404;

  bool get isValidation => statusCode == 422;

  /// Seat/hold state conflict: the request was valid but the resource is in a
  /// different state (e.g. another customer holds the seat).
  bool get isConflict => statusCode == 409;

  bool get isRateLimited => statusCode == 429;

  /// First message for [field], falling back to [message].
  String fieldMessage(String field) {
    final errors = fieldErrors[field];
    if (errors != null && errors.isNotEmpty) return errors.first;
    return message;
  }

  @override
  String toString() => message;
}

/// Central HTTP client for the Primajasa API.
///
/// Responsibilities:
/// * attach the Sanctum bearer token to every request;
/// * unwrap the `ApiResponse` envelope and normalize the mixed error format
///   (`ApiResponse::error` vs Laravel defaults) into [ApiException];
/// * translate connectivity/timeout failures to a friendly message.
class ApiClient {
  ApiClient({Dio? dio})
      : _dio = dio ?? Dio(
          BaseOptions(
            baseUrl: AppConfig.apiBaseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            headers: {'Accept': 'application/json'},
          ),
        ) {
    _dio.interceptors.add(_AuthInterceptor(this));
  }

  final Dio _dio;

  String? _token;

  /// Invoked when any request fails with 401 so the session can be cleared
  /// (wired to [AuthController]).
  void Function()? onUnauthorized;

  set token(String? value) => _token = value;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _request(() => _dio.get(path, queryParameters: query));

  /// Like [get] but returns the full envelope (or the raw body) instead of
  /// unwrapping `data`, so callers can read sibling metadata keys.
  Future<dynamic> getRaw(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get(path, queryParameters: query);
      return response.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? query,
  }) =>
      _request(() => _dio.post(path, data: data, queryParameters: query));

  Future<dynamic> put(String path, {Map<String, dynamic>? data}) =>
      _request(() => _dio.put(path, data: data));

  Future<dynamic> delete(String path, {Map<String, dynamic>? data}) =>
      _request(() => _dio.delete(path, data: data));

  /// Multipart request for endpoints that accept file uploads. Laravel
  /// form-method spoofing is used ("POST" + `_method=PUT`) because PHP does
  /// not parse multipart bodies on non-POST verbs, which would leave every
  /// field empty server-side; file entries map field name -> file.
  Future<dynamic> putMultipart(
    String path, {
    required Map<String, dynamic> fields,
    List<MapEntry<String, MultipartFile>>? files,
  }) async {
    final form = FormData();
    form.fields.add(const MapEntry('_method', 'PUT'));
    fields.forEach((key, value) {
      form.fields.add(MapEntry(key, '$value'));
    });
    if (files != null) {
      for (final entry in files) {
        form.files.add(entry);
      }
    }
    return _request(() => _dio.post(path, data: form));
  }

  Future<dynamic> _request(Future<Response<dynamic>> Function() send) async {
    try {
      final response = await send();
      return _decodeResponse(response);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  /// Returns `response.data['data']` when present, otherwise the raw body.
  dynamic _decodeResponse(Response<dynamic> response) {
    final body = response.data;
    if (body is Map<String, dynamic>) {
      if (body['success'] == true) return body['data'];
      return body;
    }
    return body;
  }

  ApiException _mapError(DioException e) {
    final statusCode = e.response?.statusCode;
    final data = e.response?.data;

    if (statusCode == 401) {
      onUnauthorized?.call();
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return const ApiException(message: 'Waktu permintaan habis. Coba lagi.');
    }

    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.unknown) {
      return const ApiException(
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    }

    if (data == null) {
      return ApiException(
        statusCode: statusCode,
        message: e.message ?? 'Terjadi kesalahan pada server.',
      );
    }

    if (data is Map<String, dynamic>) {
      final message = data['message'];
      final errors = _normalizeFieldErrors(data['errors']);
      return ApiException(
        statusCode: statusCode,
        message: message is String && message.isNotEmpty
            ? message
            : 'Terjadi kesalahan.',
        fieldErrors: errors,
      );
    }

    return ApiException(
      statusCode: statusCode,
      message: e.message ?? 'Terjadi kesalahan pada server.',
    );
  }

  Map<String, List<String>> _normalizeFieldErrors(dynamic raw) {
    if (raw is! Map) return const {};
    final result = <String, List<String>>{};
    raw.forEach((key, value) {
      if (value is List) {
        result['$key'] = value.map((v) => '$v').toList();
      } else {
        result['$key'] = ['$value'];
      }
    });
    return result;
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._client);

  final ApiClient _client;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    final token = _client._token;
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
