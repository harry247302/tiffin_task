import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/data/models.dart';
import '../../../core/data/providers.dart';
import '../../../core/data/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/ui.dart';

/// Weekly grid: a row per day, a column per meal type. Read-only unless callbacks are given.
class WeeklyMenuView extends StatelessWidget {
  final List<MenuItem> items;
  final void Function(int day, String meal)? onAdd;
  final void Function(MenuItem)? onEdit;
  final void Function(MenuItem)? onDelete;
  const WeeklyMenuView({super.key, required this.items, this.onAdd, this.onEdit, this.onDelete});

  bool get _editable => onAdd != null;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && !_editable) {
      return const FlatCard(child: EmptyState(icon: Icons.calendar_view_week_outlined, title: 'No menu items yet'));
    }
    Widget cell(int day, String meal) {
      final here = items.where((m) => m.dayOfWeek == day && m.mealType == meal).toList();
      return Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.all(10),
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: AppColors.border))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final m in here)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.itemName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if ((m.description ?? '').isNotEmpty) Text(m.description!, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
                ),
                if (_editable) ...[
                  InkWell(onTap: () => onEdit!(m), child: const Padding(padding: EdgeInsets.all(3), child: Icon(Icons.edit_outlined, size: 16))),
                  InkWell(onTap: () => onDelete!(m), child: const Padding(padding: EdgeInsets.all(3), child: Icon(Icons.delete_outline, size: 16, color: AppColors.red))),
                ],
              ]),
            ),
          if (_editable)
            InkWell(
              onTap: () => onAdd!(day, meal),
              child: const Padding(padding: EdgeInsets.symmetric(vertical: 2), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add, size: 16, color: AppColors.red), SizedBox(width: 2), Text('Add', style: TextStyle(color: AppColors.red, fontSize: 12, fontWeight: FontWeight.w600))])),
            ),
        ]),
      );
    }

    return Container(
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.border)),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth > 760 ? c.maxWidth : 760),
            child: SizedBox(
              width: c.maxWidth > 760 ? c.maxWidth : 760,
              child: Column(children: [
                Container(
                  color: AppColors.background,
                  child: Row(children: [
                    const SizedBox(width: 120, child: Padding(padding: EdgeInsets.all(12), child: Text('DAY', style: _h))),
                    for (final m in mealTypes) Expanded(child: Padding(padding: const EdgeInsets.all(12), child: Text(m.toUpperCase(), style: _h))),
                  ]),
                ),
                for (var d = 0; d < 7; d++) ...[
                  const Divider(),
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(width: 120, child: Padding(padding: const EdgeInsets.all(12), child: Text(dayNames[d], style: const TextStyle(fontWeight: FontWeight.w700)))),
                      for (final m in mealTypes) Expanded(child: cell(d, m)),
                    ]),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  static const _h = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: .4);
}

class MenuScreen extends ConsumerStatefulWidget {
  final int? initialPlan;
  const MenuScreen({super.key, this.initialPlan});
  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  int? _planId;

  @override
  void initState() {
    super.initState();
    _planId = widget.initialPlan;
  }

  Future<void> _dialog(Plan plan, {MenuItem? item, int? day, String? meal}) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => MenuItemDialog(planId: plan.id, item: item, day: day, meal: meal));
    if (ok == true) ref.invalidate(menuProvider(plan.id));
  }

  Future<void> _delete(Plan plan, MenuItem m) async {
    final ok = await showConfirmation(context, title: 'Delete menu item', message: 'Delete "${m.itemName}" from ${dayNames[m.dayOfWeek]} ${m.mealType}?', confirmText: 'Delete', danger: true);
    if (!ok || !mounted) return;
    final r = await runAction(context, () async {
      await ref.read(servicesProvider).deleteMenu(m.id);
      return true;
    }, success: 'Menu item deleted');
    if (r == true) ref.invalidate(menuProvider(plan.id));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user!;
    final plans = ref.watch(user.isAdmin ? adminPlansProvider : plansProvider((active: null, mine: false, q: '', type: null)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PageHeader(title: 'Menu Management', subtitle: 'Plan the weekly menu for each tiffin plan.'),
      AsyncView<List<Plan>>(
        value: plans,
        onRetry: () {
          ref.invalidate(adminPlansProvider);
          ref.invalidate(plansProvider);
        },
        builder: (list) {
          if (list.isEmpty) {
            return FlatCard(child: EmptyState(icon: Icons.restaurant_menu_outlined, title: 'No plans yet', message: 'Create a plan first, then add its menu.', action: PrimaryButton('New plan', icon: Icons.add, onPressed: () => context.go('/plans/new'))));
          }
          // Plans you own first: only the provider can edit a plan's menu.
          final sorted = [...list]..sort((a, b) => (b.providerId == user.id ? 1 : 0) - (a.providerId == user.id ? 1 : 0));
          final selected = sorted.where((p) => p.id == _planId).firstOrNull ?? sorted.first;
          final owner = selected.providerId == user.id;
          final menu = ref.watch(menuProvider(selected.id));
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, children: [
              CustomDropdown<int>(
                width: 360,
                label: 'Tiffin plan',
                value: selected.id,
                items: [for (final p in sorted) DropdownMenuItem(value: p.id, child: Text('${p.name}${p.providerId == user.id ? '' : '  (read-only)'}', overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _planId = v),
              ),
              if (owner) PrimaryButton('Add menu item', icon: Icons.add, onPressed: () => _dialog(selected)),
            ]),
            if (!owner)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FlatCard(color: AppColors.lightYellow, padding: const EdgeInsets.all(12), child: const Text('Only the plan’s provider can edit its menu. You are viewing it read-only.')),
              ),
            const SizedBox(height: 16),
            AsyncView<List<MenuItem>>(
              value: menu,
              onRetry: () => ref.invalidate(menuProvider(selected.id)),
              builder: (items) => WeeklyMenuView(
                items: items,
                onAdd: owner ? (d, m) => _dialog(selected, day: d, meal: m) : null,
                onEdit: owner ? (m) => _dialog(selected, item: m) : null,
                onDelete: owner ? (m) => _delete(selected, m) : null,
              ),
            ),
          ]);
        },
      ),
    ]);
  }
}

class MenuItemDialog extends ConsumerStatefulWidget {
  final int planId;
  final MenuItem? item;
  final int? day;
  final String? meal;
  const MenuItemDialog({super.key, required this.planId, this.item, this.day, this.meal});
  @override
  ConsumerState<MenuItemDialog> createState() => _MenuItemDialogState();
}

class _MenuItemDialogState extends ConsumerState<MenuItemDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.itemName);
  late final _desc = TextEditingController(text: widget.item?.description);
  late int _day = widget.item?.dayOfWeek ?? widget.day ?? 0;
  late String _meal = widget.item?.mealType ?? widget.meal ?? 'lunch';
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final svc = ref.read(servicesProvider);
    final body = {'day_of_week': _day, 'meal_type': _meal, 'item_name': _name.text.trim(), 'description': _desc.text.trim().isEmpty ? null : _desc.text.trim()};
    final r = await runAction(context, () => widget.item == null ? svc.createMenu({...body, 'plan_id': widget.planId}) : svc.updateMenu(widget.item!.id, body),
        success: widget.item == null ? 'Menu item added' : 'Menu item updated');
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.item == null ? 'Add menu item' : 'Edit menu item', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: CustomDropdown<int>(label: 'Day', value: _day, items: [for (var i = 0; i < 7; i++) DropdownMenuItem(value: i, child: Text(dayNames[i]))], onChanged: (v) => setState(() => _day = v ?? _day))),
                  const SizedBox(width: 12),
                  Expanded(child: CustomDropdown<String>(label: 'Meal', value: _meal, items: [for (final m in mealTypes) DropdownMenuItem(value: m, child: Text(label(m)))], onChanged: (v) => setState(() => _meal = v ?? _meal))),
                ]),
                const SizedBox(height: 14),
                CustomTextField(controller: _name, label: 'Food item', validator: (v) => (v == null || v.trim().isEmpty) ? 'Item name is required' : (v.trim().length > 200 ? 'Max 200 characters' : null)),
                const SizedBox(height: 14),
                CustomTextField(controller: _desc, label: 'Description (optional)', maxLines: 2),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), style: TextButton.styleFrom(foregroundColor: AppColors.muted), child: const Text('Cancel')),
          PrimaryButton('Save', busy: _busy, onPressed: _save),
        ],
      );
}
