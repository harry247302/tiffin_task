import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../realtime.dart';
import '../widgets.dart';
import 'subscription_detail_screen.dart';
import 'subscription_form_screen.dart';

class SubscriptionListScreen extends StatefulWidget {
  const SubscriptionListScreen({super.key});
  @override
  State<SubscriptionListScreen> createState() => _SubscriptionListScreenState();
}

class _SubscriptionListScreenState extends State<SubscriptionListScreen>
    with RealtimeReload<SubscriptionListScreen> {
  @override
  Set<String> get realtimeTopics => {'subscriptions', 'plans'};
  @override
  void onRealtime() => _reload();

  static const _statuses = ['pending', 'active', 'paused', 'cancelled', 'expired'];
  late Future<List<Subscription>> _future;
  String? _status;

  @override
  void initState() {
    super.initState();
    _future = api.listSubscriptions();
  }

  void _reload() => setState(() => _future = api.listSubscriptions(status: _status));

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const SubscriptionFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('New subscription'),
      ),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                    label: const Text('All'),
                    selected: _status == null,
                    onSelected: (_) {
                      _status = null;
                      _reload();
                    }),
              ),
              for (final s in _statuses)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                      label: Text(label(s)),
                      selected: _status == s,
                      onSelected: (_) {
                        _status = s;
                        _reload();
                      }),
                ),
            ],
          ),
        ),
        Expanded(
          child: FutureBody<List<Subscription>>(
            future: _future,
            onRetry: _reload,
            builder: (subs) => RefreshIndicator(
              onRefresh: () async {
                _reload();
                await _future;
              },
              child: subs.isEmpty
                  ? const EmptyState(icon: Icons.receipt_long, text: 'No subscriptions yet.')
                  : ContentWidth(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: subs.length,
                        itemBuilder: (_, i) {
                          final s = subs[i];
                          final mine = s.userId == api.userId;
                          return Card(
                            child: ListTile(
                              onTap: () => _open(SubscriptionDetailScreen(subscriptionId: s.id)),
                              title: Text(s.plan.name),
                              subtitle: Text(
                                  '${fmtDate(s.startDate)} – ${fmtDate(s.endDate)}\n${fmtMoney(s.totalAmount)}${mine ? '' : ' · customer #${s.userId}'}'),
                              isThreeLine: true,
                              trailing: StatusChip(s.status),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}
