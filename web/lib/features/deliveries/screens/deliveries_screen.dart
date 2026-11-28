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
import '../../subscriptions/screens/subscriptions_screens.dart' show customerName;

enum _Range { all, today, tomorrow, custom }

class DeliveriesScreen extends ConsumerStatefulWidget {
  final int? subscriptionId;
  const DeliveriesScreen({super.key, this.subscriptionId});
  @override
  ConsumerState<DeliveriesScreen> createState() => _DeliveriesScreenState();
}

class _DeliveriesScreenState extends ConsumerState<DeliveriesScreen> {
  _Range _range = _Range.all;
  DateTimeRange? _custom;
  String? _status;
  String? _meal;
  int? _sub;
  final _updating = <int>{};

  @override
  void initState() {
    super.initState();
    _sub = widget.subscriptionId;
  }

  bool _inRange(DateTime d) {
    switch (_range) {
      case _Range.all:
        return true;
      case _Range.today:
        return sameDay(d, today());
      case _Range.tomorrow:
        return sameDay(d, today().add(const Duration(days: 1)));
      case _Range.custom:
        return _custom == null || (!d.isBefore(_custom!.start) && !d.isAfter(_custom!.end));
    }
  }

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: today().subtract(const Duration(days: 365)),
      lastDate: today().add(const Duration(days: 730)),
      initialDateRange: _custom,
    );
    if (r != null) {
      setState(() {
        _custom = r;
        _range = _Range.custom;
      });
    }
  }

  Future<void> _setStatus(DeliveryRow r, String status) async {
    if (status == r.delivery.status || _updating.contains(r.delivery.id)) return;
    setState(() => _updating.add(r.delivery.id));
    final res = await runAction(context, () => ref.read(servicesProvider).updateDelivery(r.subscription.id, r.delivery.id, status), success: 'Delivery marked ${label(status)}');
    if (!mounted) return;
    setState(() => _updating.remove(r.delivery.id));
    if (res != null) {
      ref.invalidate(allDeliveriesProvider);
      ref.invalidate(deliveriesProvider(r.subscription.id));
    }
  }

  Future<void> _schedule() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => ScheduleDeliveryDialog(initialSubscription: _sub));
    if (ok == true) ref.invalidate(allDeliveriesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).user!;
    final names = ref.watch(customerNamesProvider);
    if (me.isAdmin) ref.watch(customersProvider);
    final rows = ref.watch(allDeliveriesProvider);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader(
        title: 'Deliveries',
        subtitle: 'Schedule and track deliveries for confirmed subscriptions.',
        actions: [PrimaryButton('Schedule delivery', icon: Icons.add, onPressed: _schedule)],
      ),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        ChoiceChip(label: const Text('All dates'), selected: _range == _Range.all, onSelected: (_) => setState(() => _range = _Range.all)),
        ChoiceChip(label: const Text('Today'), selected: _range == _Range.today, onSelected: (_) => setState(() => _range = _Range.today)),
        ChoiceChip(label: const Text('Tomorrow'), selected: _range == _Range.tomorrow, onSelected: (_) => setState(() => _range = _Range.tomorrow)),
        ChoiceChip(
          avatar: const Icon(Icons.date_range, size: 16),
          label: Text(_custom == null || _range != _Range.custom ? 'Date range' : '${fmtDate(_custom!.start)} – ${fmtDate(_custom!.end)}'),
          selected: _range == _Range.custom,
          onSelected: (_) => _pickRange(),
        ),
        const SizedBox(width: 8),
        CustomDropdown<String?>(
          width: 190,
          value: _status,
          items: [const DropdownMenuItem(value: null, child: Text('All statuses')), for (final s in deliveryStatuses) DropdownMenuItem(value: s, child: Text(label(s)))],
          onChanged: (v) => setState(() => _status = v),
        ),
        CustomDropdown<String?>(
          width: 160,
          value: _meal,
          items: [const DropdownMenuItem(value: null, child: Text('All meals')), for (final m in mealTypes) DropdownMenuItem(value: m, child: Text(label(m)))],
          onChanged: (v) => setState(() => _meal = v),
        ),
        if (_sub != null) InputChip(label: Text('Subscription #$_sub'), onDeleted: () => setState(() => _sub = null)),
      ]),
      const SizedBox(height: 16),
      AsyncView<List<DeliveryRow>>(
        value: rows,
        onRetry: () => ref.invalidate(allDeliveriesProvider),
        builder: (all) {
          final list = all.where((r) {
            if (_sub != null && r.subscription.id != _sub) return false;
            if (_status != null && r.delivery.status != _status) return false;
            if (_meal != null && r.delivery.mealType != _meal) return false;
            return _inRange(r.delivery.deliveryDate);
          }).toList();
          if (list.isEmpty) {
            return FlatCard(
              child: EmptyState(
                icon: Icons.local_shipping_outlined,
                title: 'No deliveries found',
                message: all.isEmpty ? 'Deliveries can be scheduled for active subscriptions.' : 'No deliveries match these filters.',
                action: PrimaryButton('Schedule delivery', icon: Icons.add, onPressed: _schedule),
              ),
            );
          }
          return AppDataTable(
            columns: [
              const TableCol('Date'),
              if (me.isAdmin) const TableCol('Customer'),
              const TableCol('Subscription'),
              const TableCol('Meal'),
              const TableCol('Address'),
              const TableCol('Notes'),
              const TableCol('Status'),
              const TableCol('Update'),
            ],
            rows: [
              for (final r in list)
                TableRowData([
                  Text(fmtDate(r.delivery.deliveryDate), style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (me.isAdmin) Text(customerName(names, me, r.subscription.userId)),
                  InkWell(onTap: () => context.go('/subscriptions/${r.subscription.id}'), child: Text('#${r.subscription.id} · ${r.subscription.plan.name}', style: const TextStyle(color: AppColors.red))),
                  Text(label(r.delivery.mealType)),
                  SizedBox(width: 200, child: Text(r.subscription.deliveryAddress, overflow: TextOverflow.ellipsis, maxLines: 2)),
                  SizedBox(width: 140, child: Text(r.delivery.notes ?? '—', overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted))),
                  StatusBadge(r.delivery.status),
                  _updating.contains(r.delivery.id)
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : PopupMenuButton<String>(
                          tooltip: 'Update status',
                          icon: const Icon(Icons.more_horiz),
                          onSelected: (s) => _setStatus(r, s),
                          itemBuilder: (_) => [for (final s in deliveryStatuses) PopupMenuItem(value: s, enabled: s != r.delivery.status, child: Row(children: [Icon(Icons.circle, size: 10, color: StatusBadge.colorFor(s)), const SizedBox(width: 10), Text(label(s))]))],
                        ),
                ]),
            ],
          );
        },
      ),
    ]);
  }
}

class ScheduleDeliveryDialog extends ConsumerStatefulWidget {
  final int? initialSubscription;
  const ScheduleDeliveryDialog({super.key, this.initialSubscription});
  @override
  ConsumerState<ScheduleDeliveryDialog> createState() => _ScheduleDeliveryDialogState();
}

class _ScheduleDeliveryDialogState extends ConsumerState<ScheduleDeliveryDialog> {
  final _form = GlobalKey<FormState>();
  final _notes = TextEditingController();
  int? _subId;
  DateTime? _date;
  String _meal = 'lunch';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _subId = widget.initialSubscription;
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (_date == null) {
      showToast(context, 'Select a delivery date', error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await runAction(
      context,
      () => ref.read(servicesProvider).scheduleDelivery(_subId!, {'delivery_date': apiDate(_date!), 'meal_type': _meal, if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim()}),
      success: 'Delivery scheduled',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) {
      ref.invalidate(deliveriesProvider(_subId!));
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).user!;
    final names = ref.watch(customerNamesProvider);
    final subs = ref.watch(subscriptionsProvider('active'));
    return AlertDialog(
      title: const Text('Schedule delivery', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 440,
        child: subs.when(
          loading: () => const LoadingIndicator(),
          error: (e, _) => ErrorState(error: e),
          data: (list) {
            if (list.isEmpty) return const Text('Only active subscriptions can have deliveries scheduled. Confirm a subscription first.');
            final sub = list.where((s) => s.id == _subId).firstOrNull;
            return Form(
              key: _form,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CustomDropdown<int>(
                    label: 'Subscription',
                    value: sub?.id,
                    hint: 'Select a subscription',
                    items: [for (final s in list) DropdownMenuItem(value: s.id, child: Text('#${s.id} · ${s.plan.name}${me.isAdmin ? ' · ${customerName(names, me, s.userId)}' : ''}', overflow: TextOverflow.ellipsis))],
                    validator: (v) => v == null ? 'Select a subscription' : null,
                    onChanged: (v) => setState(() {
                      _subId = v;
                      _date = null;
                    }),
                  ),
                  const SizedBox(height: 14),
                  if (sub != null) ...[
                    CustomDatePicker(label: 'Delivery date', value: _date, firstDate: sub.startDate, lastDate: sub.endDate, format: fmtDate, onChanged: (d) => setState(() => _date = d)),
                    Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(top: 4), child: Text('Between ${fmtDate(sub.startDate)} and ${fmtDate(sub.endDate)}', style: const TextStyle(color: AppColors.muted, fontSize: 12)))),
                    const SizedBox(height: 14),
                  ],
                  CustomDropdown<String>(label: 'Meal', value: _meal, items: [for (final m in mealTypes) DropdownMenuItem(value: m, child: Text(label(m)))], onChanged: (v) => setState(() => _meal = v ?? _meal)),
                  const SizedBox(height: 14),
                  CustomTextField(controller: _notes, label: 'Notes (optional)', maxLines: 2),
                ]),
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), style: TextButton.styleFrom(foregroundColor: AppColors.muted), child: const Text('Cancel')),
        PrimaryButton('Schedule', busy: _busy, onPressed: _save),
      ],
    );
  }
}
