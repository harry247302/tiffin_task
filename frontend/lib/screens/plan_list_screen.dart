import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../realtime.dart';
import '../widgets.dart';
import 'plan_detail_screen.dart';
import 'plan_form_screen.dart';

class PlanListScreen extends StatefulWidget {
  const PlanListScreen({super.key});
  @override
  State<PlanListScreen> createState() => _PlanListScreenState();
}

class _PlanListScreenState extends State<PlanListScreen> with RealtimeReload<PlanListScreen> {
  @override
  Set<String> get realtimeTopics => {'plans'};
  @override
  void onRealtime() => _reload();

  late Future<List<Plan>> _future;
  final _search = TextEditingController();
  bool _mine = false;
  bool _activeOnly = true;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Plan>> _load() => api.listPlans(
      mine: _mine, isActive: _activeOnly ? true : null, q: _search.text.trim());

  void _reload() => setState(() => _future = _load());

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const PlanFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('New plan'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(children: [
            TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Search tiffin plans',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
                suffixIcon: IconButton(icon: const Icon(Icons.clear), onPressed: () {
                  _search.clear();
                  _reload();
                }),
                isDense: true,
              ),
              onSubmitted: (_) => _reload(),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, children: [
                FilterChip(
                    label: const Text('My plans'),
                    selected: _mine,
                    onSelected: (v) {
                      _mine = v;
                      _reload();
                    }),
                FilterChip(
                    label: const Text('Active only'),
                    selected: _activeOnly,
                    onSelected: (v) {
                      _activeOnly = v;
                      _reload();
                    }),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: FutureBody<List<Plan>>(
            future: _future,
            onRetry: _reload,
            builder: (plans) => RefreshIndicator(
              onRefresh: () async {
                _reload();
                await _future;
              },
              child: plans.isEmpty
                  ? const EmptyState(icon: Icons.restaurant_menu, text: 'No plans found.\nTap "New plan" to create one.')
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 480, mainAxisExtent: 170, crossAxisSpacing: 12, mainAxisSpacing: 12),
                      itemCount: plans.length,
                      itemBuilder: (_, i) => _PlanCard(plan: plans[i], onTap: () => _open(PlanDetailScreen(planId: plans[i].id))),
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final Plan plan;
  final VoidCallback onTap;
  const _PlanCard({required this.plan, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade300)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              VegMark(plan.planType),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(plan.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
              if (!plan.isActive) const StatusChip('cancelled'),
            ]),
            const SizedBox(height: 4),
            Text(plan.description ?? '',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              Tag(label(plan.planType), icon: Icons.eco),
              Tag('${plan.mealsPerDay} meal${plan.mealsPerDay > 1 ? 's' : ''}/day', icon: Icons.restaurant),
              Tag('${plan.durationDays} days', icon: Icons.calendar_month),
            ]),
            const Spacer(),
            Row(children: [
              Text(fmtMoney(plan.price), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Subscribe'),
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
