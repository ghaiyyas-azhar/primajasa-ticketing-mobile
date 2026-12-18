import 'package:dio/dio.dart';
import 'package:primajasa_app/core/api_client.dart';
import 'dart:convert';

class MockApiClient {
  late final ApiClient client;
  final Dio dio;

  MockApiClient({Map<String, dynamic>? responses})
      : dio = Dio(
          BaseOptions(
            baseUrl: 'https://localhost:8000/api',
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            headers: {'Accept': 'application/json'},
          ),
        ) {
    dio.httpClientAdapter = _TestAdapter(responses ?? {});
    client = ApiClient(dio: dio);
    client.token = null;
    client.onUnauthorized = null;
  }

  ApiClient get apiClient => client;
  Dio get httpClient => dio;
}

class MockHttp {
  const MockHttp(this.statusCode, this.body);

  final int statusCode;
  final Object body;
}

class _TestAdapter implements HttpClientAdapter {
  _TestAdapter(this.responseByPath);

  final Map<String, dynamic> responseByPath;

  @override
  Future<ResponseBody> fetch(
    RequestOptions requestOptions,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = requestOptions.uri.path.replaceFirst('/api', '');
    final query = requestOptions.queryParameters;
    final key = '${requestOptions.method.toUpperCase()} $path${query.isNotEmpty ? '?${query.entries.map((e) => '${e.key}=${e.value}').join('&')}' : ''}';
    final raw = responseByPath[key] ?? {'success': true, 'data': []};
    var statusCode = 200;
    var body = raw;
    if (raw is MockHttp) {
      statusCode = raw.statusCode;
      body = raw.body;
    }
    final bodyString = body is String ? body : jsonEncode(body);
    return ResponseBody.fromBytes(
      utf8.encode(bodyString),
      statusCode,
      headers: {
        'content-type': ['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
