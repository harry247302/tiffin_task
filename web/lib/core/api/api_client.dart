import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import '../config.dart';

class ApiError implements Exception {
  final String message;
  final int? status;
  const ApiError(this.message, [this.status]);
  @override
  String toString() => message;
}

String _detail(dynamic data, int? status) {
  if (data is Map && data['detail'] != null) {
    final d = data['detail'];
    if (d is String) return d;
    if (d is List) {
      return d.map((e) {
        if (e is Map) {
          final loc = (e['loc'] as List?)?.where((x) => x != 'body' && x != 'query').join('.') ?? '';
          return loc.isEmpty ? '${e['msg']}' : '$loc: ${e['msg']}';
        }
        return '$e';
      }).join('\n');
    }
  }
  if (status == 403) return 'You do not have permission to do that.';
  if (status == 404) return 'Not found.';
  return 'Request failed${status == null ? '' : ' ($status)'}.';
}

/// Thin Dio wrapper: JWT header, error normalisation, 401 handling.
class ApiClient {
  final Dio dio;
  final String? Function() token;
  final void Function() onUnauthorized;

  ApiClient({required this.token, required this.onUnauthorized})
      : dio = Dio(BaseOptions(
          baseUrl: kApiBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 25),
          headers: {'Accept': 'application/json'},
        )) {
    dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      final t = token();
      if (t != null) o.headers['Authorization'] = 'Bearer $t';
      h.next(o);
    }));
  }

  Future<dynamic> _run(Future<Response<dynamic>> Function() call) async {
    try {
      return (await call()).data;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 && token() != null) onUnauthorized();
      if (e.response == null) {
        throw const ApiError('Cannot reach the server. Check your connection and the API address.');
      }
      throw ApiError(_detail(e.response?.data, status), status);
    }
  }

  Future<dynamic> get(String p, {Map<String, dynamic>? query}) => _run(() => dio.get(p, queryParameters: _clean(query)));
  Future<dynamic> post(String p, {Object? body}) => _run(() => dio.post(p, data: body));
  Future<dynamic> patch(String p, {Object? body}) => _run(() => dio.patch(p, data: body));
  Future<dynamic> delete(String p) => _run(() => dio.delete(p));

  static Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    return {for (final e in q.entries) if (e.value != null && '${e.value}'.isNotEmpty) e.key: e.value};
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    token: () => ref.read(authProvider).token,
    onUnauthorized: () => Future.microtask(() => ref.read(authProvider.notifier).sessionExpired()),
  );
});
