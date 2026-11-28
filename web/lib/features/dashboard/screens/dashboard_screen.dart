import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/data/models.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/ui.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((a) => a.user))!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader(
        title: 'Hello, ${user.name.split(' ').first}',
        subtitle: user.isAdmin ? 'Business overview across all customers.' : 'Your subscriptions and available plans.',
        actions: [
          PrimaryButton('New subscription', icon: Icons.add, onPressed: () => context.go('/subscriptions/new')),
          SecondaryButton('Browse plans', icon: Icons.restaurant_menu_outlined, onPressed: () => context.go('/plans')),
          if (user.isAdmin) SecondaryButton('New plan', icon: Icons.add, onPressed: () => context.go('/plans/new')),
        ],
      ),
      user.isAdmin ? const _AdminDashboard() : const _UserDashboard(),
    ]);
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final bool highlight;
  const _Stat(this.label, this.value, this.icon, {this.highlight = false});

  @override
  Widget build(BuildContext context) => FlatCard(
        color: highlight ? AppColors.lightYellow : null,
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: highlight ? AppColors.yellow : AppColors.lightYellow, borderRadius: BorderRadius.circular(6)),
            child: Icon(icon, color: AppColors.darkRed, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              Text(label, style: const TextStyle(color: AppColors.muted), overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      );
}

class _StatGrid extends StatelessWidget {
  final List<_Stat> stats;
  const _StatGrid(this.stats);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 1000 ? 4 : (c.maxWidth >= 600 ? 2 : 1);
        const gap = 14.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [for (final s in stats) SizedBox(width: w, child: s)]);
      });
}

/// Horizontal bar chart drawn from real counts (no fabricated data).
class _StatusBars extends StatelessWidget {
  final Map<String, int> counts;
  const _StatusBars(this.counts);

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    if (total == 0) return const EmptyState(icon: Icons.bar_chart, title: 'No subscriptions yet');
    final keys = [...subscriptionStatuses, ...counts.keys.where((k) => !subscriptionStatuses.contains(k))];
    return Column(children: [
      for (final k in keys)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            SizedBox(width: 90, child: Text(label(k), style: const TextStyle(fontWeight: FontWeight.w500))),
            Expanded(
              child: LayoutBuilder(
                builder: (c, box) => Stack(children: [
                  Container(height: 14, decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(3))),
                  Container(
                    height: 14,
                    width: box.maxWidth * ((counts[k] ?? 0) / total),
                    decoration: BoxDecoration(color: StatusBadge.colorFor(k), borderRadius: BorderRadius.circular(3)),
                  ),
                ]),
              ),
            ),
            SizedBox(width: 56, child: Text('${counts[k] ?? 0}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
    ]);
  }
}

class _RecentSubs extends StatelessWidget {
  final List<Subscription> subs;
  final Map<int, String> names;
  const _RecentSubs(this.subs, this.names);

  @override
  Widget build(BuildContext context) {
    if (subs.isEmpty) return const EmptyState(icon: Icons.receipt_long_outlined, title: 'No subscriptions yet');
    return Column(children: [
      for (final s in subs.take(6)) ...[
        InkWell(
          onTap: () => context.go('/subscriptions/${s.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('#${s.id} · ${s.plan.name}', style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                  Text('${names[s.userId] ?? 'Customer ${s.userId}'} · ${fmtDate(s.startDate)}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
              StatusBadge(s.status),
            ]),
          ),
        ),
        const Divider(),
      ],
    ]);
  }
}

class _AdminDashboard extends ConsumerWidget {
  const _AdminDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(statsProvider);
    final subs = ref.watch(subscriptionsProvider(null));
    final names = ref.watch(customerNamesProvider);
    ref.watch(customersProvider); // populate names
    return AsyncView<AdminStats>(
      value: stats,
      onRetry: () => ref.invalidate(statsProvider),
      builder: (s) {
        int c(String k) => s.byStatus[k] ?? 0;
        final charts = [
          FlatCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Subscriptions by status', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              _StatusBars(s.byStatus),
            ]),
          ),
          FlatCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Recent subscriptions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              subs.when(
                skipLoadingOnReload: true,
                loading: () => const LoadingIndicator(),
                error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(subscriptionsProvider(null))),
                data: (l) => _RecentSubs(l, names),
              ),
            ]),
          ),
        ];
        return Column(children: [
          _StatGrid([
            _Stat('Total users', '${s.users}', Icons.people_outline),
            _Stat('Tiffin plans', '${s.plans}', Icons.restaurant_menu_outlined),
            _Stat('Total subscriptions', '${s.subscriptions}', Icons.receipt_long_outlined),
            _Stat('Active revenue', fmtMoney(s.activeRevenue), Icons.currency_rupee, highlight: true),
            _Stat('Active', '${c('active')}', Icons.check_circle_outline),
            _Stat('Pending', '${c('pending')}', Icons.hourglass_empty),
            _Stat('Paused', '${c('paused')}', Icons.pause_circle_outline),
            _Stat('Cancelled', '${c('cancelled')}', Icons.cancel_outlined),
          ]),
          const SizedBox(height: 14),
          if (isMobile(context)) ...[charts[0], const SizedBox(height: 14), charts[1]] else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: charts[0]),
              const SizedBox(width: 14),
              Expanded(child: charts[1]),
            ]),
        ]);
      },
    );
  }
}

class _UserDashboard extends ConsumerWidget {
  const _UserDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subs = ref.watch(subscriptionsProvider(null));
    final plans = ref.watch(plansProvider((active: true, mine: false, q: '', type: null)));
    return AsyncView<List<Subscription>>(
      value: subs,
      onRetry: () => ref.invalidate(subscriptionsProvider(null)),
      builder: (list) {
        final by = <String, int>{};
        for (final s in list) {
          by[s.status] = (by[s.status] ?? 0) + 1;
        }
        final spent = list.where((s) => s.status == 'active' || s.status == 'paused').fold<double>(0, (a, s) => a + s.totalAmount);
        return Column(children: [
          _StatGrid([
            _Stat('My subscriptions', '${list.length}', Icons.receipt_long_outlined),
            _Stat('Active', '${by['active'] ?? 0}', Icons.check_circle_outline),
            _Stat('Pending', '${by['pending'] ?? 0}', Icons.hourglass_empty),
            _Stat('Active spend', fmtMoney(spent), Icons.currency_rupee, highlight: true),
          ]),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: FlatCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('My subscriptions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  _RecentSubs(list, const {}),
                ]),
              ),
            ),
            if (!isMobile(context)) ...[
              const SizedBox(width: 14),
              Expanded(
                child: FlatCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Available plans', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    plans.when(
                      skipLoadingOnReload: true,
                      loading: () => const LoadingIndicator(),
                      error: (e, _) => ErrorState(error: e),
                      data: (p) => p.isEmpty
                          ? const EmptyState(icon: Icons.restaurant_menu_outlined, title: 'No plans available')
                          : Column(children: [
                              for (final x in p.take(6)) ...[
                                InkWell(
                                  onTap: () => context.go('/plans/${x.id}'),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    child: Row(children: [
                                      Expanded(child: Text(x.name, style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                                      Text(fmtMoney(x.price), style: const TextStyle(fontWeight: FontWeight.w700)),
                                    ]),
                                  ),
                                ),
                                const Divider(),
                              ],
                            ]),
                    ),
                  ]),
                ),
              ),
            ],
          ]),
        ]);
      },
    );
  }
}
