import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../widgets.dart';

class PlanFormScreen extends StatefulWidget {
  final Plan? plan; // null => create
  const PlanFormScreen({super.key, this.plan});
  @override
  State<PlanFormScreen> createState() => _PlanFormScreenState();
}

class _PlanFormScreenState extends State<PlanFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late final TextEditingController _days;
  late final TextEditingController _price;
  late String _type;
  late int _meals;
  late bool _active;
  bool _busy = false;

  bool get _editing => widget.plan != null;

  @override
  void initState() {
    super.initState();
    final p = widget.plan;
    _name = TextEditingController(text: p?.name ?? '');
    _desc = TextEditingController(text: p?.description ?? '');
    _days = TextEditingController(text: p?.durationDays.toString() ?? '');
    _price = TextEditingController(text: p?.price.toStringAsFixed(2) ?? '');
    _type = p?.planType ?? 'veg';
    _meals = p?.mealsPerDay ?? 1;
    _active = p?.isActive ?? true;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      'plan_type': _type,
      'meals_per_day': _meals,
      'duration_days': int.parse(_days.text.trim()),
      'price': _price.text.trim(),
      if (_editing) 'is_active': _active,
    };
    final r = await guarded(
      context,
      () => _editing ? api.updatePlan(widget.plan!.id, body) : api.createPlan(body),
      success: _editing ? 'Plan updated' : 'Plan created',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit plan' : 'Create plan')),
      body: ContentWidth(
        maxWidth: 600,
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Plan name'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: planTypes.map((t) => DropdownMenuItem(value: t, child: Text(label(t)))).toList(),
              onChanged: (v) => setState(() => _type = v!),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: _meals,
              decoration: const InputDecoration(labelText: 'Meals per day'),
              items: [1, 2, 3].map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
              onChanged: (v) => setState(() => _meals = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _days,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Duration (days)'),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                return (n == null || n < 1 || n > 366) ? 'Enter 1 to 366' : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Price (₹)'),
              validator: (v) {
                final n = double.tryParse(v?.trim() ?? '');
                return (n == null || n < 0) ? 'Enter a valid price' : null;
              },
            ),
            if (_editing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_editing ? 'Save changes' : 'Create plan'),
            ),
          ]),
        ),
      ),
    );
  }
}
