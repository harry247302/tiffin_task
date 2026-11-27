import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../realtime.dart';
import '../widgets.dart';
import 'delivery_screen.dart';

class SubscriptionDetailScreen extends StatefulWidget {
  final int subscriptionId;
  const SubscriptionDetailScreen({super.key, required this.subscriptionId});
  @override
  State<SubscriptionDetailScreen> createState() => _SubscriptionDetailScreenState();
}

class _SubscriptionDetailScreenState extends State<SubscriptionDetailScreen>
    with RealtimeReload<SubscriptionDetailScreen> {
  @override
  Set<String> get realtimeTopics => {'subscriptions', 'plans'};
  @override
  void onRealtime() => _reload();

  late Future<Subscription> _future;

  @override
  void initState() {
    super.initState();
    _future = api.getSubscription(widget.subscriptionId);
  }

  void _reload() => setState(() => _future = api.getSubscription(widget.subscriptionId));

  Future<void> _run(Future<Subscription> Function() fn, String ok) async {
    final r = await guarded(context, fn, success: ok);
    if (r != null) _reload();
  }

  Future<void> _cancel(Subscription s) async {
    final reason = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel subscription'),
        content: TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (optional)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancel subscription')),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final text = reason.text.trim();
    await _run(() => api.cancelSubscription(s.id, text.isEmpty ? null : text), 'Subscription cancelled');
  }

  Future<void> _renew(Subscription s) async {
    final r = await guarded(context, () => api.renewSubscription(s.id), success: 'Renewal created (pending confirmation)');
    if (r != null && mounted) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => SubscriptionDetailScreen(subscriptionId: r.id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Subscription')),
      body: FutureBody<Subscription>(
        future: _future,
        onRetry: _reload,
        builder: (s) {
          final subscriber = s.userId == api.userId;
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ContentWidth(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Row(children: [
                  Expanded(child: Text(s.plan.name, style: Theme.of(context).textTheme.headlineSmall)),
                  StatusChip(s.status),
                ]),
                const SizedBox(height: 12),
                Card(
                  child: Column(children: [
                    _row('Subscription #', '${s.id}'),
                    _row('Start date', fmtDate(s.startDate)),
                    _row('End date', fmtDate(s.endDate)),
                    _row('Total', fmtMoney(s.totalAmount)),
                    _row('Meals', '${s.plan.mealsPerDay}/day · ${label(s.plan.planType)}'),
                    _row('Address', s.deliveryAddress),
                    if (s.renewedFromId != null) _row('Renewal of', '#${s.renewedFromId}'),
                    if (s.cancelReason != null) _row('Cancel reason', s.cancelReason!),
                  ]),
                ),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (s.status == 'pending')
                    FilledButton.icon(
                        icon: const Icon(Icons.check),
                        label: const Text('Confirm'),
                        onPressed: () => _run(() => api.confirmSubscription(s.id), 'Subscription confirmed')),
                  if (s.status == 'active')
                    OutlinedButton.icon(
                        icon: const Icon(Icons.pause),
                        label: const Text('Pause'),
                        onPressed: () => _run(() => api.pauseSubscription(s.id), 'Subscription paused')),
                  if (s.status == 'paused')
                    FilledButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Resume'),
                        onPressed: () => _run(() => api.resumeSubscription(s.id), 'Subscription resumed')),
                  if (subscriber && ['active', 'paused', 'expired'].contains(s.status))
                    OutlinedButton.icon(
                        icon: const Icon(Icons.autorenew), label: const Text('Renew'), onPressed: () => _renew(s)),
                  if (['pending', 'active', 'paused'].contains(s.status))
                    OutlinedButton.icon(
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Cancel'),
                      style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                      onPressed: () => _cancel(s),
                    ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.local_shipping),
                    label: const Text('Deliveries'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeliveryScreen(subscription: s))),
                  ),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _row(String k, String v) => ListTile(
        dense: true,
        title: Text(k, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240), child: Text(v, textAlign: TextAlign.right)),
      );
}
