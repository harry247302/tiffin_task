import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../realtime.dart';
import '../widgets.dart';

/// Entry point for `/admin`: shows a sign-in form unless an admin is signed in.
class AdminGate extends StatefulWidget {
  const AdminGate({super.key});
  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  @override
  Widget build(BuildContext context) => (api.isLoggedIn && api.isAdmin)
      ? AdminShell(onLogout: () async {
          await api.logout();
          if (mounted) setState(() {});
        })
      : _AdminLogin(onDone: () => setState(() {}));
}

class _AdminLogin extends StatefulWidget {
  final VoidCallback onDone;
  const _AdminLogin({required this.onDone});
  @override
  State<_AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<_AdminLogin> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.login(_email.text.trim(), _pass.text);
      if (!api.isAdmin) {
        await api.logout();
        _error = 'This account is not an administrator.';
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF3F6F4),
        body: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: SizedBox(
                width: 340,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.admin_panel_settings, size: 52, color: brandGreen),
                  const SizedBox(height: 8),
                  const Text('Admin sign in', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 20),
                  TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
                  const SizedBox(height: 12),
                  TextField(
                      controller: _pass,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                      onSubmitted: (_) => _submit()),
                  if (_error != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                  const SizedBox(height: 20),
                  SizedBox(
                      width: double.infinity,
                      child: FilledButton(onPressed: _busy ? null : _submit, child: const Text('Sign in'))),
                ]),
              ),
            ),
          ),
        ),
      );
}

class AdminShell extends StatefulWidget {
  final VoidCallback onLogout;
  const AdminShell({super.key, required this.onLogout});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _i = 0;
  static const _titles = ['Dashboard', 'Subscriptions', 'Plans', 'Users'];
  static const _icons = [Icons.dashboard, Icons.receipt_long, Icons.restaurant_menu, Icons.people];

  @override
  void initState() {
    super.initState();
    realtime.start();
  }

  @override
  void dispose() {
    realtime.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const pages = [_Dashboard(), _AdminSubs(), _AdminPlans(), _AdminUsers()];
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text('Admin · ${_titles[_i]}'),
        actions: [
          Center(child: Text(api.userName ?? '')),
          IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: widget.onLogout),
        ],
      ),
      body: Row(children: [
        NavigationRail(
          selectedIndex: _i,
          labelType: NavigationRailLabelType.all,
          onDestinationSelected: (i) => setState(() => _i = i),
          destinations: [
            for (var k = 0; k < 4; k++) NavigationRailDestination(icon: Icon(_icons[k]), label: Text(_titles[k])),
          ],
        ),
        const VerticalDivider(width: 1),
        Expanded(child: IndexedStack(index: _i, children: pages)),
      ]),
    );
  }
}

/// Base for admin tabs: loads data, reloads on realtime events.
abstract class _AdminTab<W extends StatefulWidget, T> extends State<W> with RealtimeReload<W> {
  @override
  Set<String> get realtimeTopics => {'plans', 'subscriptions'};
  @override
  void onRealtime() => reload();

  late Future<T> future;
  Future<T> load();

  @override
  void initState() {
    super.initState();
    future = load();
  }

  void reload() {
    if (mounted) setState(() => future = load());
  }
}

class _Dashboard extends StatefulWidget {
  const _Dashboard();
  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends _AdminTab<_Dashboard, Map<String, dynamic>> {
  @override
  Future<Map<String, dynamic>> load() => api.adminStats();

  Widget _tile(String t, String v, IconData i) => SizedBox(
        width: 220,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Icon(i, color: brandGreen, size: 30),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Text(t, style: TextStyle(color: Colors.grey.shade700)),
              ]),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => FutureBody<Map<String, dynamic>>(
        future: future,
        onRetry: reload,
        builder: (s) {
          final by = Map<String, dynamic>.from(s['subscriptions_by_status'] ?? {});
          return ListView(padding: const EdgeInsets.all(16), children: [
            Wrap(spacing: 12, runSpacing: 12, children: [
              _tile('Users', '${s['users']}', Icons.people),
              _tile('Plans', '${s['plans']}', Icons.restaurant_menu),
              _tile('Subscriptions', '${s['subscriptions']}', Icons.receipt_long),
              _tile('Deliveries', '${s['deliveries']}', Icons.delivery_dining),
              _tile('Active revenue', fmtMoney((s['active_revenue'] as num).toDouble()), Icons.currency_rupee),
            ]),
            const SizedBox(height: 24),
            const Text('Subscriptions by status', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 8, children: [
              for (final e in by.entries)
                Row(mainAxisSize: MainAxisSize.min, children: [StatusChip(e.key), Text('  ${e.value}')]),
              if (by.isEmpty) const Text('No subscriptions yet.'),
            ]),
          ]);
        },
      );
}

class _AdminSubs extends StatefulWidget {
  const _AdminSubs();
  @override
  State<_AdminSubs> createState() => _AdminSubsState();
}

class _AdminSubsState extends _AdminTab<_AdminSubs, List<Subscription>> {
  String? _status;
  @override
  Future<List<Subscription>> load() => api.adminSubscriptions(status: _status);

  Future<void> _act(Future<Object?> Function() fn, String ok) async {
    final r = await guarded(context, fn, success: ok);
    if (r != null) reload();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(spacing: 8, children: [
              for (final s in [null, 'pending', 'active', 'paused', 'cancelled'])
                ChoiceChip(
                    label: Text(s == null ? 'All' : label(s)),
                    selected: _status == s,
                    onSelected: (_) {
                      _status = s;
                      reload();
                    }),
            ]),
          ),
        ),
        Expanded(
          child: FutureBody<List<Subscription>>(
            future: future,
            onRetry: reload,
            builder: (subs) => subs.isEmpty
                ? const EmptyState(icon: Icons.receipt_long, text: 'No subscriptions.')
                : ListView(padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                    for (final s in subs)
                      Card(
                        child: ListTile(
                          title: Text('#${s.id} · ${s.plan.name} · user ${s.userId}'),
                          subtitle: Text(
                              '${fmtDate(s.startDate)} → ${fmtDate(s.endDate)} · ${fmtMoney(s.totalAmount)}\n${s.deliveryAddress}'),
                          isThreeLine: true,
                          trailing: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            StatusChip(s.status),
                            if (s.status == 'pending')
                              IconButton(
                                  tooltip: 'Confirm',
                                  icon: const Icon(Icons.check_circle_outline),
                                  onPressed: () => _act(() => api.confirmSubscription(s.id), 'Confirmed')),
                            if (s.status == 'active')
                              IconButton(
                                  tooltip: 'Pause',
                                  icon: const Icon(Icons.pause_circle_outline),
                                  onPressed: () => _act(() => api.pauseSubscription(s.id), 'Paused')),
                            if (s.status == 'paused')
                              IconButton(
                                  tooltip: 'Resume',
                                  icon: const Icon(Icons.play_circle_outline),
                                  onPressed: () => _act(() => api.resumeSubscription(s.id), 'Resumed')),
                            if (['pending', 'active', 'paused'].contains(s.status))
                              IconButton(
                                  tooltip: 'Cancel',
                                  icon: const Icon(Icons.cancel_outlined),
                                  onPressed: () async {
                                    if (await confirm(context, 'Cancel subscription', 'Cancel #${s.id}?',
                                        yes: 'Cancel it')) {
                                      _act(() => api.cancelSubscription(s.id, 'Cancelled by admin'), 'Cancelled');
                                    }
                                  }),
                          ]),
                        ),
                      ),
                  ]),
          ),
        ),
      ]);
}

class _AdminPlans extends StatefulWidget {
  const _AdminPlans();
  @override
  State<_AdminPlans> createState() => _AdminPlansState();
}

class _AdminPlansState extends _AdminTab<_AdminPlans, List<Plan>> {
  @override
  Future<List<Plan>> load() => api.adminPlans();

  @override
  Widget build(BuildContext context) => FutureBody<List<Plan>>(
        future: future,
        onRetry: reload,
        builder: (plans) => ListView(padding: const EdgeInsets.all(12), children: [
          for (final p in plans)
            Card(
              child: ListTile(
                leading: VegMark(p.planType),
                title: Text('${p.name} · ${fmtMoney(p.price)}'),
                subtitle: Text(
                    '${label(p.planType)} · ${p.durationDays} days · ${p.mealsPerDay}/day · provider ${p.providerId}'),
                trailing: Switch(
                  value: p.isActive,
                  onChanged: (v) async {
                    final r = await guarded(context, () => api.adminSetPlanActive(p.id, v));
                    if (r != null) reload();
                  },
                ),
              ),
            ),
        ]),
      );
}

class _AdminUsers extends StatefulWidget {
  const _AdminUsers();
  @override
  State<_AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends _AdminTab<_AdminUsers, List<User>> {
  @override
  Set<String> get realtimeTopics => {};
  @override
  Future<List<User>> load() => api.adminUsers();

  @override
  Widget build(BuildContext context) => FutureBody<List<User>>(
        future: future,
        onRetry: reload,
        builder: (users) => ListView(padding: const EdgeInsets.all(12), children: [
          for (final u in users)
            Card(
              child: ListTile(
                leading: CircleAvatar(child: Text(u.name.isEmpty ? '?' : u.name[0].toUpperCase())),
                title: Text(u.name),
                subtitle: Text(u.email),
                trailing: u.isAdmin ? const Tag('Admin') : null,
              ),
            ),
        ]),
      );
}
