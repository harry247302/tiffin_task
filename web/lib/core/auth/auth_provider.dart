import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config.dart';

class AppUser {
  final int id;
  final String name;
  final String email;
  final bool isAdmin;
  const AppUser({required this.id, required this.name, required this.email, required this.isAdmin});
  factory AppUser.fromJson(Map<String, dynamic> j) =>
      AppUser(id: j['id'], name: j['name'], email: j['email'], isAdmin: j['is_admin'] == true);
}

enum AuthStatus { loading, signedOut, signedIn }

class AuthState {
  final AuthStatus status;
  final String? token;
  final AppUser? user;
  final String? notice;
  const AuthState(this.status, {this.token, this.user, this.notice});
}

/// Owns the JWT (kept in secure storage) and the current user.
class AuthNotifier extends Notifier<AuthState> {
  static const _key = 'jwt';
  final _storage = const FlutterSecureStorage();
  // Auth calls use a bare Dio: the API client itself depends on this provider.
  final _dio = Dio(BaseOptions(baseUrl: kApiBaseUrl, connectTimeout: const Duration(seconds: 15)));

  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthState(AuthStatus.loading);
  }

  Future<void> _restore() async {
    String? t;
    try {
      t = await _storage.read(key: _key);
    } catch (_) {}
    if (t == null) {
      state = const AuthState(AuthStatus.signedOut);
      return;
    }
    try {
      state = AuthState(AuthStatus.signedIn, token: t, user: await _me(t));
    } catch (e) {
      final expired = e is DioException && e.response?.statusCode == 401;
      if (expired) await _storage.delete(key: _key);
      state = AuthState(AuthStatus.signedOut,
          notice: expired ? 'Your session has expired. Please sign in again.' : 'Cannot reach the server.');
    }
  }

  Future<AppUser> _me(String token) async {
    final r = await _dio.get('/auth/me', options: Options(headers: {'Authorization': 'Bearer $token'}));
    return AppUser.fromJson(r.data);
  }

  String _err(Object e) {
    if (e is DioException) {
      final d = e.response?.data;
      if (d is Map && d['detail'] is String) return d['detail'];
      if (d is Map && d['detail'] is List) {
        return (d['detail'] as List).map((x) => x is Map ? '${x['msg']}' : '$x').join('\n');
      }
      if (e.response == null) return 'Cannot reach the server. Check your connection.';
    }
    return 'Something went wrong. Please try again.';
  }

  Future<void> _complete(Response r) async {
    final token = r.data['access_token'] as String;
    await _storage.write(key: _key, value: token);
    state = AuthState(AuthStatus.signedIn, token: token, user: await _me(token)); // reads is_admin
  }

  /// Returns an error message, or null on success.
  Future<String?> login(String email, String password) async {
    try {
      await _complete(await _dio.post('/auth/login', data: {'email': email, 'password': password}));
      return null;
    } catch (e) {
      return _err(e);
    }
  }

  Future<String?> register(String name, String email, String password) async {
    try {
      await _complete(await _dio.post('/auth/register', data: {'name': name, 'email': email, 'password': password}));
      return null;
    } catch (e) {
      return _err(e);
    }
  }

  Future<void> logout() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
    state = const AuthState(AuthStatus.signedOut);
  }

  void sessionExpired() {
    if (state.status != AuthStatus.signedIn) return;
    _storage.delete(key: _key);
    state = const AuthState(AuthStatus.signedOut, notice: 'Your session has expired. Please sign in again.');
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
