import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../widgets.dart';

/// Create a subscription. Pass [plan] to pre-select one.
class SubscriptionFormScreen extends StatefulWidget {
  final Plan? plan;
  const SubscriptionFormScreen({super.key, this.plan});
  @override
  State<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends State<SubscriptionFormScreen> {
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController();
  late Future<List<Plan>> _plans;
  Plan? _plan;
  DateTime _start = DateTime.now();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _plan = widget.plan;
    _plans = api.listPlans(isActive: true);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _start = d);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final r = await guarded(
      context,
      () => api.createSubscription({
        'plan_id': _plan!.id,
        'start_date': apiDate(_start),
        'delivery_address': _address.text.trim(),
      }),
      success: 'Subscription created. Confirm it to activate.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create subscription')),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(color: Colors.white, boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, -2))
          ]),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_plan == null ? '—' : fmtMoney(_plan!.price),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text('Total', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ]),
            ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Create subscription'),
            ),
          ]),
        ),
      ),
      body: FutureBody<List<Plan>>(
        future: _plans,
        onRetry: () => setState(() => _plans = api.listPlans(isActive: true)),
        builder: (plans) {
          // keep the dropdown value in sync with the loaded list instances
          final selected = _plan == null ? null : plans.where((p) => p.id == _plan!.id).firstOrNull;
          final end = _plan == null ? null : _start.add(Duration(days: _plan!.durationDays - 1));
          return ContentWidth(
            maxWidth: 600,
            child: Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (_plan != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFFAF3),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: brandGreen)),
                    child: Row(children: [
                      VegMark(_plan!.planType),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_plan!.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          const SizedBox(height: 2),
                          Text('${_plan!.durationDays} days · ${_plan!.mealsPerDay} meal(s)/day',
                              style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                        ]),
                      ),
                      Text(fmtMoney(_plan!.price), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ]),
                  ),
                DropdownButtonFormField<Plan>(
                  value: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Plan'),
                  items: plans
                      .map((p) => DropdownMenuItem(value: p, child: Text('${p.name} · ${fmtMoney(p.price)}', overflow: TextOverflow.ellipsis)))
                      .toList(),
                  validator: (v) => v == null ? 'Select a plan' : null,
                  onChanged: (v) => setState(() => _plan = v),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Start date', suffixIcon: Icon(Icons.calendar_today)),
                    child: Text(fmtDate(_start)),
                  ),
                ),
                if (end != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Ends on ${fmtDate(end)} · Total ${fmtMoney(_plan!.price)}'),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _address,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Delivery address'),
                  validator: (v) => (v == null || v.trim().length < 3) ? 'Enter a delivery address' : null,
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}
