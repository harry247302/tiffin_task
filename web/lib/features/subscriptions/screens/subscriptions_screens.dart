import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/data/models.dart';
import '../../../core/data/providers.dart';
import '../../../core/data/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/ui.dart';

String customerName(Map<int, String> names, AppUser me, int userId) =>
    userId == me.id ? '${me.name} (you)' : (names[userId] ?? 'Customer #$userId');

void _refreshSubs(WidgetRef ref, [int? id]) {
  ref.invalidate(subscriptionsProvider);
  ref.invalidate(allDeliveriesProvider);
  if (id != null) {
    ref.invalidate(subscriptionProvider(id));
    ref.invalidate(deliveriesProvider(id));
  }
}

// ============================================================ list
class SubscriptionsScreen extends ConsumerStatefulWidget {
  const SubscriptionsScreen({super.key});
  @override
  ConsumerState<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends ConsumerState<SubscriptionsScreen> {
  String? _status;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).user!;
    final names = ref.watch(customerNamesProvider);
    if (me.isAdmin) ref.watch(customersProvider);
    final subs = ref.watch(subscriptionsProvider(_status));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader(
        title: 'Subscriptions',
        subtitle: me.isAdmin ? 'Every subscription across all customers.' : 'Your subscriptions and those on your plans.',
        actions: [PrimaryButton('New subscription', icon: Icons.add, onPressed: () => context.go('/subscriptions/new'))],
      ),
      Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SearchField(hint: me.isAdmin ? 'Search ID, plan, customer, address' : 'Search ID, plan, address', width: 320, onChanged: (v) => setState(() => _q = v)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in [null, ...subscriptionStatuses]) ChoiceChip(label: Text(s == null ? 'All' : label(s)), selected: _status == s, onSelected: (_) => setState(() => _status = s)),
        ]),
      ]),
      const SizedBox(height: 16),
      AsyncView<List<Subscription>>(
        value: subs,
        onRetry: () => ref.invalidate(subscriptionsProvider),
        builder: (all) {
          final q = _q.trim().toLowerCase();
          final list = q.isEmpty
              ? all
              : all.where((s) => '#${s.id} ${s.id} ${s.plan.name} ${s.deliveryAddress} ${names[s.userId] ?? ''}'.toLowerCase().contains(q)).toList();
          if (list.isEmpty) {
            return FlatCard(
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No subscriptions found',
                action: PrimaryButton('New subscription', icon: Icons.add, onPressed: () => context.go('/subscriptions/new')),
              ),
            );
          }
          return AppDataTable(
            columns: [
              const TableCol('ID'),
              if (me.isAdmin) const TableCol('Customer'),
              const TableCol('Plan'),
              const TableCol('Start'),
              const TableCol('End'),
              const TableCol('Amount', numeric: true),
              const TableCol('Status'),
              const TableCol('Actions'),
            ],
            rows: [
              for (final s in list)
                TableRowData(onTap: () => context.go('/subscriptions/${s.id}'), [
                  Text('#${s.id}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (me.isAdmin) Text(names[s.userId] ?? 'Customer #${s.userId}'),
                  SizedBox(width: 180, child: Text(s.plan.name, overflow: TextOverflow.ellipsis)),
                  Text(fmtDate(s.startDate)),
                  Text(fmtDate(s.endDate)),
                  Text(fmtMoney(s.totalAmount), style: const TextStyle(fontWeight: FontWeight.w600)),
                  StatusBadge(s.status),
                  IconButton(tooltip: 'View details', icon: const Icon(Icons.visibility_outlined, size: 20), onPressed: () => context.go('/subscriptions/${s.id}')),
                ]),
            ],
          );
        },
      ),
    ]);
  }
}

// ============================================================ create
class SubscriptionFormScreen extends ConsumerStatefulWidget {
  final int? planId;
  const SubscriptionFormScreen({super.key, this.planId});
  @override
  ConsumerState<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends ConsumerState<SubscriptionFormScreen> {
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController();
  int? _planId;
  DateTime _start = today();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _planId = widget.planId;
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final r = await runAction(
      context,
      () => ref.read(servicesProvider).createSubscription({'plan_id': _planId, 'start_date': apiDate(_start), 'delivery_address': _address.text.trim()}),
      success: 'Subscription created. Confirm it to activate.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) {
      _refreshSubs(ref);
      context.go('/subscriptions/${r.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(plansProvider((active: true, mine: false, q: '', type: null)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PageHeader(title: 'New subscription', subtitle: 'Choose a plan, a start date and where to deliver.'),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: AsyncView<List<Plan>>(
          value: plans,
          onRetry: () => ref.invalidate(plansProvider),
          builder: (list) {
            if (list.isEmpty) {
              return const FlatCard(child: EmptyState(icon: Icons.restaurant_menu_outlined, title: 'No active plans available'));
            }
            final plan = list.where((p) => p.id == _planId).firstOrNull;
            final end = plan == null ? null : _start.add(Duration(days: plan.durationDays - 1));
            return Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FormSection(title: 'Plan', children: [
                  CustomDropdown<int>(
                    label: 'Tiffin plan',
                    value: plan?.id,
                    hint: 'Select a plan',
                    items: [for (final p in list) DropdownMenuItem(value: p.id, child: Text('${p.name} · ${fmtMoney(p.price)}', overflow: TextOverflow.ellipsis))],
                    validator: (v) => v == null ? 'Select a plan' : null,
                    onChanged: (v) => setState(() => _planId = v),
                  ),
                  if (plan != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.lightYellow, borderRadius: BorderRadius.circular(6)),
                      child: Text('${label(plan.planType)} · ${plan.mealsPerDay} meal(s)/day · ${plan.durationDays} days · ${fmtMoney(plan.price)}'),
                    ),
                ]),
                const SizedBox(height: 14),
                FormSection(title: 'Schedule & delivery', children: [
                  CustomDatePicker(
                    label: 'Start date',
                    value: _start,
                    firstDate: today(),
                    lastDate: today().add(const Duration(days: 365)),
                    format: fmtDate,
                    onChanged: (d) => setState(() => _start = d),
                  ),
                  if (end != null) Text('Ends on ${fmtDate(end)}', style: const TextStyle(color: AppColors.muted)),
                  CustomTextField(controller: _address, label: 'Delivery address', maxLines: 3, validator: (v) => (v == null || v.trim().length < 3) ? 'Enter a delivery address (min 3 characters)' : null),
                ]),
                const SizedBox(height: 14),
                FlatCard(
                  child: Row(children: [
                    const Expanded(child: Text('Total', style: TextStyle(color: AppColors.muted))),
                    Text(plan == null ? '—' : fmtMoney(plan.price), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  ]),
                ),
                const SizedBox(height: 20),
                Row(children: [
                  PrimaryButton('Create subscription', busy: _busy, onPressed: _save),
                  const SizedBox(width: 10),
                  SecondaryButton('Cancel', onPressed: () => context.canPop() ? context.pop() : context.go('/subscriptions')),
                ]),
              ]),
            );
          },
        ),
      ),
    ]);
  }
}

// ============================================================ details
class SubscriptionDetailScreen extends ConsumerStatefulWidget {
  final int id;
  const SubscriptionDetailScreen({super.key, required this.id});
  @override
  ConsumerState<SubscriptionDetailScreen> createState() => _SubscriptionDetailScreenState();
}

class _SubscriptionDetailScreenState extends ConsumerState<SubscriptionDetailScreen> {
  bool _busy = false;

  Future<void> _do(Future<Subscription> Function(Services s) fn, String ok, {String? confirmTitle, String? confirmMsg, bool danger = false, String? confirmText}) async {
    if (_busy) return;
    if (confirmTitle != null) {
      final yes = await showConfirmation(context, title: confirmTitle, message: confirmMsg ?? '', confirmText: confirmText ?? 'Confirm', danger: danger);
      if (!yes || !mounted) return;
    }
    setState(() => _busy = true);
    await runAction(context, () => fn(ref.read(servicesProvider)), success: ok);
    if (!mounted) return;
    setState(() => _busy = false);
    _refreshSubs(ref, widget.id);
  }

  Future<void> _cancel(Subscription s) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel subscription', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Cancel subscription #${s.id}? Scheduled deliveries will be cancelled too.'),
            const SizedBox(height: 14),
            CustomTextField(controller: reason, label: 'Reason (optional)', maxLines: 3),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), style: TextButton.styleFrom(foregroundColor: AppColors.muted), child: const Text('Keep subscription')),
          FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: AppColors.darkRed), child: const Text('Cancel subscription')),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (ok != true || !mounted) return;
    await _do((svc) => svc.cancel(s.id, text.isEmpty ? null : text), 'Subscription cancelled');
  }

  Future<void> _renew(Subscription s) async {
    final addr = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Renew subscription', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 440,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FlatCard(
              color: AppColors.background,
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.plan.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${fmtDate(s.startDate)} → ${fmtDate(s.endDate)} · ${fmtMoney(s.plan.price)}', style: const TextStyle(color: AppColors.muted)),
              ]),
            ),
            const SizedBox(height: 14),
            Text('Current address: ${s.deliveryAddress}', style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 10),
            CustomTextField(controller: addr, label: 'New delivery address (optional)', hint: 'Leave empty to keep the current address', maxLines: 2),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), style: TextButton.styleFrom(foregroundColor: AppColors.muted), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Renew')),
        ],
      ),
    );
    final text = addr.text.trim();
    addr.dispose();
    if (ok != true || !mounted) return;
    if (text.isNotEmpty && text.length < 3) {
      showToast(context, 'Address must be at least 3 characters', error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await runAction(context, () => ref.read(servicesProvider).renew(s.id, text.isEmpty ? null : text), success: 'Renewal created. Confirm it to activate.');
    if (!mounted) return;
    setState(() => _busy = false);
    _refreshSubs(ref, s.id);
    if (r != null) context.go('/subscriptions/${r.id}');
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).user!;
    final names = ref.watch(customerNamesProvider);
    if (me.isAdmin) ref.watch(customersProvider);
    return AsyncView<Subscription>(
      value: ref.watch(subscriptionProvider(widget.id)),
      onRetry: () => ref.invalidate(subscriptionProvider(widget.id)),
      builder: (s) {
        final isSubscriber = s.userId == me.id;
        final deliveries = ref.watch(deliveriesProvider(s.id));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PageHeader(
            title: 'Subscription #${s.id}',
            subtitle: s.plan.name,
            actions: [
              if (s.status == 'pending') PrimaryButton('Confirm', icon: Icons.check, busy: _busy, onPressed: () => _do((x) => x.confirm(s.id), 'Subscription confirmed', confirmTitle: 'Confirm subscription', confirmMsg: 'Activate subscription #${s.id}?')),
              if (s.status == 'active') SecondaryButton('Pause', icon: Icons.pause, onPressed: _busy ? null : () => _do((x) => x.pause(s.id), 'Subscription paused', confirmTitle: 'Pause subscription', confirmMsg: 'Pause #${s.id}? When resumed, the end date is extended by the paused days.', confirmText: 'Pause')),
              if (s.status == 'paused') PrimaryButton('Resume', icon: Icons.play_arrow, busy: _busy, onPressed: () => _do((x) => x.resume(s.id), 'Subscription resumed', confirmTitle: 'Resume subscription', confirmMsg: 'Resume #${s.id}? The end date will be extended by the number of paused days.', confirmText: 'Resume')),
              if (isSubscriber && const ['active', 'expired', 'paused'].contains(s.status)) SecondaryButton('Renew', icon: Icons.autorenew, onPressed: _busy ? null : () => _renew(s)),
              if (const ['pending', 'active', 'paused'].contains(s.status)) SecondaryButton('Cancel', icon: Icons.cancel_outlined, danger: true, onPressed: _busy ? null : () => _cancel(s)),
              if (s.status == 'active') SecondaryButton('Deliveries', icon: Icons.local_shipping_outlined, onPressed: () => context.go('/deliveries?sub=${s.id}')),
            ],
          ),
          LayoutBuilder(builder: (context, c) {
            final details = FlatCard(
              child: Column(children: [
                InfoRow('Status', Align(alignment: Alignment.centerLeft, child: StatusBadge(s.status))),
                const Divider(),
                InfoRow('Customer', Text(customerName(names, me, s.userId))),
                InfoRow('Plan', InkWell(onTap: () => context.go('/plans/${s.planId}'), child: Text(s.plan.name, style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600)))),
                InfoRow('Amount', Text(fmtMoney(s.totalAmount))),
                InfoRow('Period', Text('${fmtDate(s.startDate)} → ${fmtDate(s.endDate)}')),
                InfoRow('Delivery address', Text(s.deliveryAddress)),
                InfoRow('Created', Text(fmtDateTime(s.createdAt))),
              ]),
            );
            final side = FlatCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Delivery statistics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                deliveries.when(
                  skipLoadingOnReload: true,
                  loading: () => const LoadingIndicator(),
                  error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(deliveriesProvider(s.id))),
                  data: (d) {
                    if (d.isEmpty) return const Text('No deliveries scheduled yet.', style: TextStyle(color: AppColors.muted));
                    final by = <String, int>{};
                    for (final x in d) {
                      by[x.status] = (by[x.status] ?? 0) + 1;
                    }
                    return Column(children: [
                      InfoRow('Total', Text('${d.length}')),
                      for (final e in by.entries) InfoRow(label(e.key), Text('${e.value}')),
                    ]);
                  },
                ),
                const Divider(height: 28),
                const Text('History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                _Event('Created', fmtDateTime(s.createdAt)),
                if (s.renewedFromId != null) _Event('Renewal of', '#${s.renewedFromId}', onTap: () => context.go('/subscriptions/${s.renewedFromId}')),
                if (s.pausedAt != null) _Event('Paused', fmtDateTime(s.pausedAt!)),
                if (s.cancelledAt != null) _Event('Cancelled', fmtDateTime(s.cancelledAt!) + ((s.cancelReason ?? '').isEmpty ? '' : '\nReason: ${s.cancelReason}')),
              ]),
            );
            if (c.maxWidth < 900) return Column(children: [details, const SizedBox(height: 14), side]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: details), const SizedBox(width: 14), Expanded(flex: 2, child: side)]);
          }),
        ]);
      },
    );
  }
}

class _Event extends StatelessWidget {
  final String title, text;
  final VoidCallback? onTap;
  const _Event(this.title, this.text, {this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 5, right: 10), child: Icon(Icons.circle, size: 8, color: AppColors.yellow)),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), Text(text, style: TextStyle(color: onTap == null ? AppColors.muted : AppColors.red))])),
          ]),
        ),
      );
}
