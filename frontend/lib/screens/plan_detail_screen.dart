import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../realtime.dart';
import '../widgets.dart';
import 'menu_item_dialog.dart';
import 'plan_form_screen.dart';
import 'subscription_form_screen.dart';

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String caption;
  const _Stat(this.icon, this.value, this.caption);
  @override
  Widget build(BuildContext context) => Column(children: [
        Icon(icon, size: 22, color: Colors.grey.shade700),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        Text(caption, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ]);
}

class PlanDetailScreen extends StatefulWidget {
  final int planId;
  const PlanDetailScreen({super.key, required this.planId});
  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> with RealtimeReload<PlanDetailScreen> {
  @override
  Set<String> get realtimeTopics => {'plans', 'menu'};
  @override
  void onRealtime() => _reload();

  late Future<(Plan, List<MenuItem>)> _future;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<(Plan, List<MenuItem>)> _load() async {
    final r = await Future.wait([api.getPlan(widget.planId), api.planMenu(widget.planId)]);
    return (r[0] as Plan, r[1] as List<MenuItem>);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _editPlan(Plan p) async {
    final ok = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => PlanFormScreen(plan: p)));
    if (ok == true) {
      _changed = true;
      _reload();
    }
  }

  Future<void> _deactivate(Plan p) async {
    if (!await confirm(context, 'Deactivate plan', 'New subscriptions will no longer be possible for "${p.name}".',
        yes: 'Deactivate')) return;
    if (!mounted) return;
    final r = await guarded(context, () => api.deactivatePlan(p.id), success: 'Plan deactivated');
    if (r != null) {
      _changed = true;
      _reload();
    }
  }

  Future<void> _menuDialog(Plan p, {MenuItem? item}) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => MenuItemDialog(planId: p.id, item: item));
    if (ok == true) _reload();
  }

  Future<void> _deleteMenu(MenuItem m) async {
    if (!await confirm(context, 'Delete menu item', 'Delete "${m.itemName}"?', yes: 'Delete')) return;
    if (!mounted) return;
    final r = await guarded(context, () async {
      await api.deleteMenu(m.id);
      return true;
    }, success: 'Menu item deleted');
    if (r == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Plan details')),
        body: FutureBody<(Plan, List<MenuItem>)>(
          future: _future,
          onRetry: _reload,
          builder: (data) {
            final plan = data.$1;
            final menu = data.$2;
            final owner = plan.providerId == api.userId;
            return ContentWidth(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(plan.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      if ((plan.description ?? '').isNotEmpty)
                        Text(plan.description!, style: TextStyle(color: Colors.grey.shade700)),
                      const SizedBox(height: 6),
                      Text(plan.isActive ? 'Open · Accepting subscriptions' : 'Closed',
                          style: TextStyle(
                              color: plan.isActive ? brandGreen : Colors.red, fontWeight: FontWeight.w500)),
                    ]),
                  ),
                  if (plan.isActive)
                    FilledButton.icon(
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Subscribe'),
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => SubscriptionFormScreen(plan: plan))),
                    ),
                ]),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _Stat(Icons.eco_outlined, label(plan.planType), 'Type'),
                  _Stat(Icons.calendar_month_outlined, '${plan.durationDays} days', 'Duration'),
                  _Stat(Icons.restaurant_outlined, '${plan.mealsPerDay}/day', 'Meals'),
                  _Stat(Icons.currency_rupee, fmtMoney(plan.price), 'Price'),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (owner) ...[
                    OutlinedButton.icon(
                        icon: const Icon(Icons.edit), label: const Text('Edit'), onPressed: () => _editPlan(plan)),
                    if (plan.isActive)
                      OutlinedButton.icon(
                          icon: const Icon(Icons.block),
                          label: const Text('Deactivate'),
                          onPressed: () => _deactivate(plan)),
                  ],
                ]),
                const Divider(height: 32),
                Row(children: [
                  const Expanded(child: Text('Menu this week', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
                  if (owner)
                    TextButton.icon(
                        icon: const Icon(Icons.add), label: const Text('Add item'), onPressed: () => _menuDialog(plan)),
                ]),
                if (menu.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No menu items yet.')),
                for (var d = 0; d < 7; d++)
                  if (menu.any((m) => m.dayOfWeek == d))
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade300)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Tag(dayNames[d], color: Colors.green.shade800),
                          const SizedBox(height: 4),
                          for (final m in menu.where((m) => m.dayOfWeek == d))
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: SizedBox(
                                  width: 64,
                                  child: Text(m.mealType.toUpperCase(),
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600, letterSpacing: .5))),
                              title: Text(m.itemName, style: const TextStyle(fontWeight: FontWeight.w500)),
                              subtitle: (m.description ?? '').isEmpty ? null : Text(m.description!),
                              trailing: owner
                                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                                      IconButton(
                                          tooltip: 'Edit',
                                          icon: const Icon(Icons.edit, size: 20),
                                          onPressed: () => _menuDialog(plan, item: m)),
                                      IconButton(
                                          tooltip: 'Delete',
                                          icon: const Icon(Icons.delete_outline, size: 20),
                                          onPressed: () => _deleteMenu(m)),
                                    ])
                                  : null,
                            ),
                        ]),
                      ),
                    ),
              ]),
            );
          },
        ),
      ),
    );
  }
}
