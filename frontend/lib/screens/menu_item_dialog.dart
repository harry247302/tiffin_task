import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../widgets.dart';

/// Add / edit a menu item. Pops `true` when saved.
class MenuItemDialog extends StatefulWidget {
  final int planId;
  final MenuItem? item;
  const MenuItemDialog({super.key, required this.planId, this.item});
  @override
  State<MenuItemDialog> createState() => _MenuItemDialogState();
}

class _MenuItemDialogState extends State<MenuItemDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late int _day;
  late String _meal;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final m = widget.item;
    _name = TextEditingController(text: m?.itemName ?? '');
    _desc = TextEditingController(text: m?.description ?? '');
    _day = m?.dayOfWeek ?? 0;
    _meal = m?.mealType ?? 'lunch';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final desc = _desc.text.trim().isEmpty ? null : _desc.text.trim();
    final r = await guarded(context, () {
      if (widget.item == null) {
        return api.createMenu({
          'plan_id': widget.planId,
          'day_of_week': _day,
          'meal_type': _meal,
          'item_name': _name.text.trim(),
          'description': desc,
        });
      }
      return api.updateMenu(widget.item!.id, {
        'day_of_week': _day,
        'meal_type': _meal,
        'item_name': _name.text.trim(),
        'description': desc,
      });
    }, success: 'Menu item saved');
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item == null ? 'Add menu item' : 'Edit menu item'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<int>(
                value: _day,
                decoration: const InputDecoration(labelText: 'Day'),
                items: [for (var i = 0; i < 7; i++) DropdownMenuItem(value: i, child: Text(dayNames[i]))],
                onChanged: (v) => setState(() => _day = v!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _meal,
                decoration: const InputDecoration(labelText: 'Meal'),
                items: mealTypes.map((t) => DropdownMenuItem(value: t, child: Text(label(t)))).toList(),
                onChanged: (v) => setState(() => _meal = v!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Item name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _desc,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description (optional)'),
              ),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
