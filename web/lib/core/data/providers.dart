import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import 'models.dart';
import 'realtime.dart';
import 'services.dart';

typedef PlanFilter = ({bool? active, bool mine, String q, String? type});

final plansProvider = FutureProvider.autoDispose.family<List<Plan>, PlanFilter>((ref, f) {
  ref.watch(ticksProvider.select((m) => m['plans']));
  return ref.watch(servicesProvider).plans(isActive: f.active, mine: f.mine, q: f.q, planType: f.type);
});

final adminPlansProvider = FutureProvider.autoDispose<List<Plan>>((ref) {
  ref.watch(ticksProvider.select((m) => m['plans']));
  return ref.watch(servicesProvider).adminPlans();
});

final planProvider = FutureProvider.autoDispose.family<Plan, int>((ref, id) {
  ref.watch(ticksProvider.select((m) => m['plans']));
  return ref.watch(servicesProvider).plan(id);
});

final menuProvider = FutureProvider.autoDispose.family<List<MenuItem>, int>((ref, planId) {
  ref.watch(ticksProvider.select((m) => m['menu']));
  return ref.watch(servicesProvider).menu(planId);
});

/// Admins see every subscription; everyone else sees their own (and those on their plans).
final subscriptionsProvider = FutureProvider.autoDispose.family<List<Subscription>, String?>((ref, status) {
  ref.watch(ticksProvider.select((m) => m['subscriptions']));
  final admin = ref.watch(authProvider.select((a) => a.user?.isAdmin ?? false));
  final s = ref.watch(servicesProvider);
  return admin ? s.adminSubscriptions(status: status) : s.subscriptions(status: status);
});

final subscriptionProvider = FutureProvider.autoDispose.family<Subscription, int>((ref, id) {
  ref.watch(ticksProvider.select((m) => m['subscriptions']));
  return ref.watch(servicesProvider).subscription(id);
});

final deliveriesProvider = FutureProvider.autoDispose.family<List<Delivery>, int>((ref, subId) {
  ref.watch(ticksProvider.select((m) => m['subscriptions']));
  return ref.watch(servicesProvider).deliveries(subId);
});

/// There is no global deliveries endpoint, so this gathers the per-subscription ones.
final allDeliveriesProvider = FutureProvider.autoDispose<List<DeliveryRow>>((ref) async {
  final subs = await ref.watch(subscriptionsProvider(null).future);
  final svc = ref.watch(servicesProvider);
  final relevant = subs.where((s) => s.status != 'pending');
  final lists = await Future.wait(relevant.map((s) async {
    final ds = await svc.deliveries(s.id);
    return ds.map((d) => DeliveryRow(d, s));
  }));
  return lists.expand((e) => e).toList()
    ..sort((a, b) => a.delivery.deliveryDate.compareTo(b.delivery.deliveryDate));
});

final statsProvider = FutureProvider.autoDispose<AdminStats>((ref) {
  ref.watch(ticksProvider.select((m) => (m['plans'] ?? 0) + (m['subscriptions'] ?? 0)));
  return ref.watch(servicesProvider).stats();
});

final customersProvider = FutureProvider.autoDispose<List<Customer>>((ref) => ref.watch(servicesProvider).customers());

/// user id -> name, only populated for admins (the only ones allowed to list users).
final customerNamesProvider = Provider.autoDispose<Map<int, String>>((ref) {
  final admin = ref.watch(authProvider.select((a) => a.user?.isAdmin ?? false));
  if (!admin) return const {};
  final list = ref.watch(customersProvider).asData?.value ?? const [];
  return {for (final c in list) c.id: c.name};
});
