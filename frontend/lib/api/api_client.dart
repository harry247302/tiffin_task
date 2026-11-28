import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Single HTTP entry point. Adds the JWT Bearer token to every request and
/// converts error responses into [ApiException]s with readable messages.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  final http.Client _client = http.Client();
  String? _token;
  int? userId;
  String? userName;
  bool isAdmin = false;
  void Function()? onUnauthorized;

  bool get isLoggedIn => _token != null;
  String? get token => _token;

  Future<void> loadSession() async {
    final p = await SharedPreferences.getInstance();
    _token = p.getString('token');
    userId = p.getInt('user_id');
    userName = p.getString('user_name');
    isAdmin = p.getBool('is_admin') ?? false;
  }

  Future<void> _saveSession(String? token, User? u) async {
    final p = await SharedPreferences.getInstance();
    _token = token;
    userId = u?.id;
    userName = u?.name;
    isAdmin = u?.isAdmin ?? false;
    if (token == null) {
      await p.remove('token');
      await p.remove('user_id');
      await p.remove('user_name');
      await p.remove('is_admin');
    } else {
      await p.setString('token', token);
      await p.setInt('user_id', u!.id);
      await p.setString('user_name', u.name);
      await p.setBool('is_admin', u.isAdmin);
    }
  }

  Future<dynamic> _send(String method, String path,
      {Map<String, String?>? query, Object? body}) async {
    final qp = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.isNotEmpty) qp[k] = v;
    });
    final uri = Uri.parse('$kBaseUrl$path').replace(queryParameters: qp.isEmpty ? null : qp);
    final req = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(
          await _client.send(req).timeout(const Duration(seconds: 25)));
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Please try again.');
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your connection.');
    }

    if (res.statusCode == 204) return null;
    dynamic data;
    if (res.body.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        data = null;
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    if (res.statusCode == 401 && _token != null && !path.startsWith('/auth/')) {
      await _saveSession(null, null);
      onUnauthorized?.call();
    }
    throw ApiException(_errorText(data, res.statusCode), res.statusCode);
  }

  String _errorText(dynamic data, int status) {
    if (data is Map && data['detail'] != null) {
      final d = data['detail'];
      if (d is String) return d;
      if (d is List) {
        return d.map((e) {
          if (e is Map) {
            final loc = (e['loc'] as List?)?.where((x) => x != 'body').join('.') ?? '';
            return loc.isEmpty ? '${e['msg']}' : '$loc: ${e['msg']}';
          }
          return '$e';
        }).join('\n');
      }
    }
    return 'Request failed ($status)';
  }

  // ---------------- auth
  Future<void> login(String email, String password) async {
    final r = await _send('POST', '/auth/login', body: {'email': email, 'password': password});
    await _saveSession(r['access_token'], User.fromJson(r['user']));
  }

  Future<void> register(String name, String email, String password) async {
    final r = await _send('POST', '/auth/register',
        body: {'name': name, 'email': email, 'password': password});
    await _saveSession(r['access_token'], User.fromJson(r['user']));
  }

  Future<void> logout() => _saveSession(null, null);

  // ---------------- plans
  Future<List<Plan>> listPlans({bool? isActive, bool mine = false, String? q, String? planType}) async {
    final r = await _send('GET', '/tiffin/plans', query: {
      'is_active': isActive?.toString(),
      'mine': mine ? 'true' : null,
      'q': q,
      'plan_type': planType,
    });
    return (r as List).map((e) => Plan.fromJson(e)).toList();
  }

  Future<Plan> getPlan(int id) async => Plan.fromJson(await _send('GET', '/tiffin/plans/$id'));
  Future<Plan> createPlan(Map<String, dynamic> b) async =>
      Plan.fromJson(await _send('POST', '/tiffin/plans', body: b));
  Future<Plan> updatePlan(int id, Map<String, dynamic> b) async =>
      Plan.fromJson(await _send('PATCH', '/tiffin/plans/$id', body: b));
  Future<Plan> deactivatePlan(int id) async =>
      Plan.fromJson(await _send('PATCH', '/tiffin/plans/$id/deactivate'));

  // ---------------- menu
  Future<List<MenuItem>> planMenu(int planId) async {
    final r = await _send('GET', '/tiffin/plans/$planId/menu');
    return (r as List).map((e) => MenuItem.fromJson(e)).toList();
  }

  Future<MenuItem> createMenu(Map<String, dynamic> b) async =>
      MenuItem.fromJson(await _send('POST', '/tiffin/menu', body: b));
  Future<MenuItem> updateMenu(int id, Map<String, dynamic> b) async =>
      MenuItem.fromJson(await _send('PATCH', '/tiffin/menu/$id', body: b));
  Future<void> deleteMenu(int id) async => _send('DELETE', '/tiffin/menu/$id');

  // ---------------- subscriptions
  Future<List<Subscription>> listSubscriptions({String? status}) async {
    final r = await _send('GET', '/subscriptions/', query: {'status': status});
    return (r as List).map((e) => Subscription.fromJson(e)).toList();
  }

  Future<Subscription> getSubscription(int id) async =>
      Subscription.fromJson(await _send('GET', '/subscriptions/$id'));
  Future<Subscription> createSubscription(Map<String, dynamic> b) async =>
      Subscription.fromJson(await _send('POST', '/subscriptions/', body: b));
  Future<Subscription> confirmSubscription(int id) async =>
      Subscription.fromJson(await _send('PATCH', '/subscriptions/$id/confirm'));
  Future<Subscription> cancelSubscription(int id, String? reason) async =>
      Subscription.fromJson(
          await _send('PATCH', '/subscriptions/$id/cancel', body: {'reason': reason}));
  Future<Subscription> pauseSubscription(int id) async =>
      Subscription.fromJson(await _send('PATCH', '/subscriptions/$id/pause'));
  Future<Subscription> resumeSubscription(int id) async =>
      Subscription.fromJson(await _send('PATCH', '/subscriptions/$id/resume'));
  Future<Subscription> renewSubscription(int id, {String? address}) async =>
      Subscription.fromJson(await _send('POST', '/subscriptions/$id/renew',
          body: address == null ? <String, dynamic>{} : {'delivery_address': address}));

  // ---------------- deliveries
  Future<List<Delivery>> listDeliveries(int subId) async {
    final r = await _send('GET', '/subscriptions/$subId/deliveries');
    return (r as List).map((e) => Delivery.fromJson(e)).toList();
  }

  Future<Delivery> scheduleDelivery(int subId, Map<String, dynamic> b) async =>
      Delivery.fromJson(await _send('POST', '/subscriptions/$subId/deliveries', body: b));
  Future<Delivery> updateDelivery(int subId, int id, String status) async =>
      Delivery.fromJson(await _send('PATCH', '/subscriptions/$subId/deliveries/$id',
          body: {'status': status}));
}

extension AdminApi on ApiClient {
  Future<Map<String, dynamic>> adminStats() async =>
      Map<String, dynamic>.from(await _send('GET', '/admin/stats'));
  Future<List<User>> adminUsers() async =>
      (await _send('GET', '/admin/users') as List).map((e) => User.fromJson(e)).toList();
  Future<List<Plan>> adminPlans() async =>
      (await _send('GET', '/admin/plans') as List).map((e) => Plan.fromJson(e)).toList();
  Future<Plan> adminSetPlanActive(int id, bool active) async =>
      Plan.fromJson(await _send('PATCH', '/admin/plans/$id', body: {'is_active': active}));
  Future<List<Subscription>> adminSubscriptions({String? status}) async =>
      (await _send('GET', '/admin/subscriptions', query: {'status': status}) as List)
          .map((e) => Subscription.fromJson(e))
          .toList();
}

final api = ApiClient.instance;
