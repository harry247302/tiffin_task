import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'models.dart';

List<T> _list<T>(dynamic r, T Function(Map<String, dynamic>) f) =>
    (r as List).map((e) => f(Map<String, dynamic>.from(e))).toList();

/// Every REST call the app makes lives here, one method per backend endpoint.
class Services {
  final ApiClient api;
  Services(this.api);

  // ---- plans
  Future<List<Plan>> plans({bool? isActive, bool mine = false, String? q, String? planType}) async =>
      _list(
          await api.get('/tiffin/plans', query: {
            'is_active': isActive,
            'mine': mine ? true : null,
            'q': q?.trim(),
            'plan_type': planType,
            'limit': 200,
          }),
          Plan.fromJson);
  Future<List<Plan>> adminPlans() async => _list(await api.get('/admin/plans'), Plan.fromJson);
  Future<Plan> plan(int id) async => Plan.fromJson(await api.get('/tiffin/plans/$id'));
  Future<Plan> createPlan(Map<String, dynamic> b) async => Plan.fromJson(await api.post('/tiffin/plans', body: b));
  Future<Plan> updatePlan(int id, Map<String, dynamic> b) async =>
      Plan.fromJson(await api.patch('/tiffin/plans/$id', body: b));
  Future<Plan> adminUpdatePlan(int id, Map<String, dynamic> b) async =>
      Plan.fromJson(await api.patch('/admin/plans/$id', body: b));
  Future<Plan> deactivatePlan(int id) async => Plan.fromJson(await api.patch('/tiffin/plans/$id/deactivate'));

  // ---- menu
  Future<List<MenuItem>> menu(int planId) async => _list(await api.get('/tiffin/plans/$planId/menu'), MenuItem.fromJson);
  Future<MenuItem> createMenu(Map<String, dynamic> b) async => MenuItem.fromJson(await api.post('/tiffin/menu', body: b));
  Future<MenuItem> updateMenu(int id, Map<String, dynamic> b) async =>
      MenuItem.fromJson(await api.patch('/tiffin/menu/$id', body: b));
  Future<void> deleteMenu(int id) => api.delete('/tiffin/menu/$id');

  // ---- subscriptions
  Future<List<Subscription>> subscriptions({String? status}) async =>
      _list(await api.get('/subscriptions/', query: {'status': status, 'limit': 200}), Subscription.fromJson);
  Future<List<Subscription>> adminSubscriptions({String? status}) async =>
      _list(await api.get('/admin/subscriptions', query: {'status': status}), Subscription.fromJson);
  Future<Subscription> subscription(int id) async => Subscription.fromJson(await api.get('/subscriptions/$id'));
  Future<Subscription> createSubscription(Map<String, dynamic> b) async =>
      Subscription.fromJson(await api.post('/subscriptions/', body: b));
  Future<Subscription> confirm(int id) async => Subscription.fromJson(await api.patch('/subscriptions/$id/confirm'));
  Future<Subscription> cancel(int id, String? reason) async =>
      Subscription.fromJson(await api.patch('/subscriptions/$id/cancel', body: {'reason': reason}));
  Future<Subscription> pause(int id) async => Subscription.fromJson(await api.patch('/subscriptions/$id/pause'));
  Future<Subscription> resume(int id) async => Subscription.fromJson(await api.patch('/subscriptions/$id/resume'));
  Future<Subscription> renew(int id, String? address) async => Subscription.fromJson(
      await api.post('/subscriptions/$id/renew', body: address == null ? <String, dynamic>{} : {'delivery_address': address}));

  // ---- deliveries
  Future<List<Delivery>> deliveries(int subId) async =>
      _list(await api.get('/subscriptions/$subId/deliveries'), Delivery.fromJson);
  Future<Delivery> scheduleDelivery(int subId, Map<String, dynamic> b) async =>
      Delivery.fromJson(await api.post('/subscriptions/$subId/deliveries', body: b));
  Future<Delivery> updateDelivery(int subId, int id, String status, {String? notes}) async =>
      Delivery.fromJson(await api.patch('/subscriptions/$subId/deliveries/$id',
          body: {'status': status, 'notes': ?notes}));

  // ---- admin
  Future<AdminStats> stats() async => AdminStats.fromJson(Map<String, dynamic>.from(await api.get('/admin/stats')));
  Future<List<Customer>> customers() async => _list(await api.get('/admin/users'), Customer.fromJson);
}

final servicesProvider = Provider<Services>((ref) => Services(ref.watch(apiClientProvider)));
