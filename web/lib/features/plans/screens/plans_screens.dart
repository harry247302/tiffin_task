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
import '../../menu/screens/menu_screen.dart' show WeeklyMenuView;

bool canManagePlan(AppUser u, Plan p) => u.isAdmin || p.providerId == u.id;

/// Applies the right endpoint: owners use /tiffin/plans, admins fall back to /admin/plans.
Future<Plan> savePlanChange(Services s, AppUser u, Plan p, Map<String, dynamic> body) =>
    p.providerId == u.id ? s.updatePlan(p.id, body) : s.adminUpdatePlan(p.id, body);

// ============================================================ list
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});
  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  String _q = '';
  bool? _active;
  String? _type;
  bool _mine = false;

  Future<void> _deactivate(Plan p) async {
    final user = ref.read(authProvider).user!;
    final ok = await showConfirmation(context,
        title: 'Deactivate plan',
        message: 'New subscriptions will no longer be possible for "${p.name}". Existing subscriptions are not affected.',
        confirmText: 'Deactivate',
        danger: true);
    if (!ok || !mounted) return;
    final svc = ref.read(servicesProvider);
    await runAction(context, () => p.providerId == user.id ? svc.deactivatePlan(p.id) : svc.adminUpdatePlan(p.id, {'is_active': false}),
        success: 'Plan deactivated');
    ref.invalidate(plansProvider);
    ref.invalidate(adminPlansProvider);
  }

  Future<void> _activate(Plan p) async {
    final user = ref.read(authProvider).user!;
    await runAction(context, () => savePlanChange(ref.read(servicesProvider), user, p, {'is_active': true}), success: 'Plan activated');
    ref.invalidate(plansProvider);
    ref.invalidate(adminPlansProvider);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user!;
    final filter = (active: _active, mine: _mine, q: _q, type: _type);
    final AsyncValue<List<Plan>> plans;
    if (user.isAdmin) {
      // /admin/plans has no filters, so filter the full list here.
      plans = ref.watch(adminPlansProvider).whenData((l) => l.where((p) {
            if (_active != null && p.isActive != _active) return false;
            if (_type != null && p.planType != _type) return false;
            if (_mine && p.providerId != user.id) return false;
            if (_q.trim().isNotEmpty && !p.name.toLowerCase().contains(_q.trim().toLowerCase())) return false;
            return true;
          }).toList());
    } else {
      plans = ref.watch(plansProvider(filter));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader(
        title: 'Tiffin Plans',
        subtitle: user.isAdmin ? 'All plans across every provider.' : 'Browse available plans or manage your own.',
        actions: [PrimaryButton('New plan', icon: Icons.add, onPressed: () => context.go('/plans/new'))],
      ),
      Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SearchField(hint: 'Search plans by name', onChanged: (v) => setState(() => _q = v)),
        CustomDropdown<bool?>(
          width: 160,
          value: _active,
          items: const [
            DropdownMenuItem(value: null, child: Text('All statuses')),
            DropdownMenuItem(value: true, child: Text('Active')),
            DropdownMenuItem(value: false, child: Text('Inactive')),
          ],
          onChanged: (v) => setState(() => _active = v),
        ),
        CustomDropdown<String?>(
          width: 170,
          value: _type,
          items: [
            const DropdownMenuItem(value: null, child: Text('All types')),
            for (final t in planTypes) DropdownMenuItem(value: t, child: Text(label(t))),
          ],
          onChanged: (v) => setState(() => _type = v),
        ),
        FilterChip(label: const Text('My plans'), selected: _mine, onSelected: (v) => setState(() => _mine = v)),
      ]),
      const SizedBox(height: 16),
      AsyncView<List<Plan>>(
        value: plans,
        onRetry: () {
          ref.invalidate(plansProvider);
          ref.invalidate(adminPlansProvider);
        },
        builder: (list) {
          if (list.isEmpty) {
            return FlatCard(
              child: EmptyState(
                icon: Icons.restaurant_menu_outlined,
                title: 'No plans found',
                message: 'Try different filters or create a new plan.',
                action: PrimaryButton('New plan', icon: Icons.add, onPressed: () => context.go('/plans/new')),
              ),
            );
          }
          return AppDataTable(
            columns: const [
              TableCol('Plan'),
              TableCol('Type'),
              TableCol('Meals/day', numeric: true),
              TableCol('Duration'),
              TableCol('Price', numeric: true),
              TableCol('Status'),
              TableCol('Actions'),
            ],
            rows: [
              for (final p in list)
                TableRowData(onTap: () => context.go('/plans/${p.id}'), [
                  SizedBox(
                    width: 220,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                      if ((p.description ?? '').isNotEmpty) Text(p.description!, style: const TextStyle(color: AppColors.muted, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  Text(label(p.planType)),
                  Text('${p.mealsPerDay}'),
                  Text('${p.durationDays} days'),
                  Text(fmtMoney(p.price), style: const TextStyle(fontWeight: FontWeight.w600)),
                  StatusBadge(p.isActive ? 'active' : 'inactive'),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: 'View', icon: const Icon(Icons.visibility_outlined, size: 20), onPressed: () => context.go('/plans/${p.id}')),
                    if (canManagePlan(user, p)) ...[
                      IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => context.go('/plans/${p.id}/edit')),
                      if (p.isActive)
                        IconButton(tooltip: 'Deactivate', icon: const Icon(Icons.block, size: 20, color: AppColors.red), onPressed: () => _deactivate(p))
                      else
                        IconButton(tooltip: 'Activate', icon: const Icon(Icons.check_circle_outline, size: 20, color: AppColors.green), onPressed: () => _activate(p)),
                    ],
                  ]),
                ]),
            ],
          );
        },
      ),
    ]);
  }
}

// ============================================================ create / edit
class PlanFormScreen extends ConsumerStatefulWidget {
  final int? planId;
  const PlanFormScreen({super.key, this.planId});
  @override
  ConsumerState<PlanFormScreen> createState() => _PlanFormScreenState();
}

class _PlanFormScreenState extends ConsumerState<PlanFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  final _days = TextEditingController(text: '30');
  String _type = 'veg';
  int _meals = 1;
  bool _active = true;
  bool _busy = false;
  Plan? _loaded;

  void _fill(Plan p) {
    if (_loaded != null) return;
    _loaded = p;
    _name.text = p.name;
    _desc.text = p.description ?? '';
    _price.text = p.price.toStringAsFixed(2);
    _days.text = '${p.durationDays}';
    _type = p.planType;
    _meals = p.mealsPerDay;
    _active = p.isActive;
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final user = ref.read(authProvider).user!;
    final svc = ref.read(servicesProvider);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      'plan_type': _type,
      'meals_per_day': _meals,
      'duration_days': int.parse(_days.text.trim()),
      'price': double.parse(_price.text.trim()).toStringAsFixed(2),
    };
    setState(() => _busy = true);
    final r = await runAction(context, () {
      if (_loaded == null) return svc.createPlan(body);
      body['is_active'] = _active;
      return savePlanChange(svc, user, _loaded!, body);
    }, success: _loaded == null ? 'Plan created' : 'Plan updated');
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) {
      ref.invalidate(plansProvider);
      ref.invalidate(adminPlansProvider);
      context.go('/plans/${r.id}');
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _price.dispose();
    _days.dispose();
    super.dispose();
  }

  Widget _body() => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FormSection(title: 'Plan details', children: [
            CustomTextField(
                controller: _name,
                label: 'Plan name',
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : (v.trim().length > 150 ? 'Max 150 characters' : null)),
            CustomTextField(controller: _desc, label: 'Description (optional)', maxLines: 3),
            Wrap(spacing: 14, runSpacing: 14, children: [
              CustomDropdown<String>(
                width: 240,
                label: 'Plan type',
                value: _type,
                items: [for (final t in planTypes) DropdownMenuItem(value: t, child: Text(label(t)))],
                onChanged: (v) => setState(() => _type = v ?? _type),
              ),
              CustomDropdown<int>(
                width: 240,
                label: 'Meals per day',
                value: _meals,
                items: [for (final m in [1, 2, 3]) DropdownMenuItem(value: m, child: Text('$m'))],
                onChanged: (v) => setState(() => _meals = v ?? _meals),
              ),
            ]),
          ]),
          const SizedBox(height: 14),
          FormSection(title: 'Pricing & duration', children: [
            Wrap(spacing: 14, runSpacing: 14, children: [
              SizedBox(
                width: 240,
                child: CustomTextField(
                  controller: _days,
                  label: 'Duration (days)',
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    return (n == null || n < 1 || n > 366) ? 'Enter 1 to 366' : null;
                  },
                ),
              ),
              SizedBox(
                width: 240,
                child: CustomTextField(
                  controller: _price,
                  label: 'Price (₹)',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final n = double.tryParse(v?.trim() ?? '');
                    return (n == null || n < 0 || n >= 100000000) ? 'Enter a valid price' : null;
                  },
                ),
              ),
            ]),
            if (_loaded != null)
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Plan is active'), value: _active, onChanged: (v) => setState(() => _active = v)),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            PrimaryButton(_loaded == null ? 'Create plan' : 'Save changes', busy: _busy, onPressed: _save),
            const SizedBox(width: 10),
            SecondaryButton('Cancel', onPressed: () => context.canPop() ? context.pop() : context.go('/plans')),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.planId != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader(title: editing ? 'Edit plan' : 'New plan', subtitle: editing ? 'Update the plan details.' : 'Create a tiffin plan customers can subscribe to.'),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: editing
            ? AsyncView<Plan>(
                value: ref.watch(planProvider(widget.planId!)),
                onRetry: () => ref.invalidate(planProvider(widget.planId!)),
                builder: (p) {
                  final u = ref.read(authProvider).user!;
                  if (!canManagePlan(u, p)) {
                    return const FlatCard(child: EmptyState(icon: Icons.lock_outline, title: 'Not allowed', message: 'You can only edit your own plans.'));
                  }
                  _fill(p);
                  return _body();
                },
              )
            : _body(),
      ),
    ]);
  }
}

// ============================================================ details
class PlanDetailScreen extends ConsumerWidget {
  final int planId;
  const PlanDetailScreen({super.key, required this.planId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user!;
    return AsyncView<Plan>(
      value: ref.watch(planProvider(planId)),
      onRetry: () => ref.invalidate(planProvider(planId)),
      builder: (p) {
        final manage = canManagePlan(user, p);
        final menu = ref.watch(menuProvider(planId));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PageHeader(
            title: p.name,
            subtitle: '${label(p.planType)} · ${p.durationDays} days · ${p.mealsPerDay} meal(s)/day',
            actions: [
              if (p.isActive) PrimaryButton('Subscribe', icon: Icons.add, onPressed: () => context.go('/subscriptions/new?plan=${p.id}')),
              if (manage) SecondaryButton('Edit', icon: Icons.edit_outlined, onPressed: () => context.go('/plans/${p.id}/edit')),
              if (p.providerId == user.id) SecondaryButton('Manage menu', icon: Icons.calendar_view_week_outlined, onPressed: () => context.go('/menu?plan=${p.id}')),
              if (manage && p.isActive)
                SecondaryButton('Deactivate', icon: Icons.block, danger: true, onPressed: () async {
                  final ok = await showConfirmation(context,
                      title: 'Deactivate plan', message: 'New subscriptions will no longer be possible for "${p.name}".', confirmText: 'Deactivate', danger: true);
                  if (!ok || !context.mounted) return;
                  final svc = ref.read(servicesProvider);
                  final r = await runAction(context, () => p.providerId == user.id ? svc.deactivatePlan(p.id) : svc.adminUpdatePlan(p.id, {'is_active': false}), success: 'Plan deactivated');
                  if (r != null) {
                    ref.invalidate(planProvider(p.id));
                    ref.invalidate(plansProvider);
                    ref.invalidate(adminPlansProvider);
                  }
                }),
            ],
          ),
          FlatCard(
            child: Column(children: [
              InfoRow('Status', Align(alignment: Alignment.centerLeft, child: StatusBadge(p.isActive ? 'active' : 'inactive'))),
              const Divider(),
              InfoRow('Price', Text(fmtMoney(p.price))),
              InfoRow('Duration', Text('${p.durationDays} days')),
              InfoRow('Meals per day', Text('${p.mealsPerDay}')),
              InfoRow('Plan type', Text(label(p.planType))),
              InfoRow('Description', Text((p.description ?? '').isEmpty ? '—' : p.description!)),
              InfoRow('Provider', Text('#${p.providerId}${p.providerId == user.id ? ' (you)' : ''}')),
              InfoRow('Created', Text(fmtDate(p.createdAt))),
            ]),
          ),
          const SizedBox(height: 20),
          const Text('Weekly menu', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          AsyncView<List<MenuItem>>(
            value: menu,
            onRetry: () => ref.invalidate(menuProvider(planId)),
            builder: (items) => WeeklyMenuView(items: items),
          ),
        ]);
      },
    );
  }
}
