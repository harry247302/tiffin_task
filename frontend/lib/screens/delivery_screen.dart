import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../realtime.dart';
import '../widgets.dart';

/// Delivery scheduling & tracking for one subscription.
class DeliveryScreen extends StatefulWidget {
  final Subscription subscription;
  const DeliveryScreen({super.key, required this.subscription});
  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> with RealtimeReload<DeliveryScreen> {
  @override
  Set<String> get realtimeTopics => {'subscriptions'};
  @override
  void onRealtime() => _reload();

  static const _statuses = ['scheduled', 'out_for_delivery', 'delivered', 'missed', 'cancelled'];
  late Future<List<Delivery>> _future;

  Subscription get sub => widget.subscription;
  bool get _isProvider => sub.plan.providerId == api.userId;

  @override
  void initState() {
    super.initState();
    _future = api.listDeliveries(sub.id);
  }

  void _reload() => setState(() => _future = api.listDeliveries(sub.id));

  Future<void> _schedule() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => _ScheduleDialog(sub: sub));
    if (ok == true) _reload();
  }

  Future<void> _setStatus(Delivery d, String status) async {
    final r = await guarded(context, () => api.updateDelivery(sub.id, d.id, status), success: 'Marked ${label(status)}');
    if (r != null) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Deliveries')),
      floatingActionButton: sub.status == 'active'
          ? FloatingActionButton.extended(onPressed: _schedule, icon: const Icon(Icons.add), label: const Text('Schedule'))
          : null,
      body: FutureBody<List<Delivery>>(
        future: _future,
        onRetry: _reload,
        builder: (list) => RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _future;
          },
          child: list.isEmpty
              ? EmptyState(
                  icon: Icons.local_shipping,
                  text: sub.status == 'active'
                      ? 'No deliveries scheduled yet.'
                      : 'No deliveries. Deliveries can be scheduled once the subscription is active.')
              : ContentWidth(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final d = list[i];
                      final options = _isProvider ? _statuses : ['cancelled'];
                      return Card(
                        child: ListTile(
                          leading: Icon(Icons.local_shipping, color: StatusChip.colorFor(d.status)),
                          title: Text('${fmtDate(d.deliveryDate)} · ${label(d.mealType)}'),
                          subtitle: Text([
                            if (d.deliveredAt != null) 'Delivered ${d.deliveredAt}'.split('.').first,
                            if ((d.notes ?? '').isNotEmpty) d.notes!,
                          ].join('\n')),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            StatusChip(d.status),
                            if (d.status != 'delivered' && d.status != 'cancelled')
                              PopupMenuButton<String>(
                                tooltip: 'Update status',
                                onSelected: (s) => _setStatus(d, s),
                                itemBuilder: (_) => options
                                    .where((s) => s != d.status)
                                    .map((s) => PopupMenuItem(value: s, child: Text(label(s))))
                                    .toList(),
                              ),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }
}

class _ScheduleDialog extends StatefulWidget {
  final Subscription sub;
  const _ScheduleDialog({required this.sub});
  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  late DateTime _date;
  String _meal = 'lunch';
  final _notes = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final s = widget.sub;
    _date = today.isBefore(s.startDate) ? s.startDate : (today.isAfter(s.endDate) ? s.endDate : today);
  }

  Future<void> _pick() async {
    final d = await showDatePicker(
        context: context, initialDate: _date, firstDate: widget.sub.startDate, lastDate: widget.sub.endDate);
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final r = await guarded(
      context,
      () => api.scheduleDelivery(widget.sub.id, {
        'delivery_date': apiDate(_date),
        'meal_type': _meal,
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      }),
      success: 'Delivery scheduled',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Schedule delivery'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            InkWell(
              onTap: _pick,
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Date', suffixIcon: Icon(Icons.calendar_today)),
                child: Text(fmtDate(_date)),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _meal,
              decoration: const InputDecoration(labelText: 'Meal'),
              items: mealTypes.map((t) => DropdownMenuItem(value: t, child: Text(label(t)))).toList(),
              onChanged: (v) => setState(() => _meal = v!),
            ),
            const SizedBox(height: 12),
            TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Schedule')),
      ],
    );
  }
}
