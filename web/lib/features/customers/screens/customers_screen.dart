import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/models.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/ui.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});
  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const PageHeader(title: 'Customers', subtitle: 'All registered accounts.'),
        SearchField(hint: 'Search by name or email', width: 320, onChanged: (v) => setState(() => _q = v)),
        const SizedBox(height: 16),
        AsyncView<List<Customer>>(
          value: ref.watch(customersProvider),
          onRetry: () => ref.invalidate(customersProvider),
          builder: (all) {
            final q = _q.trim().toLowerCase();
            final list = q.isEmpty ? all : all.where((c) => c.name.toLowerCase().contains(q) || c.email.toLowerCase().contains(q)).toList();
            if (list.isEmpty) return const FlatCard(child: EmptyState(icon: Icons.people_outline, title: 'No customers found'));
            // The API returns id, name, email and role only; there is no registration date or account status.
            return AppDataTable(
              columns: const [TableCol('ID'), TableCol('Name'), TableCol('Email'), TableCol('Role')],
              rows: [
                for (final c in list)
                  TableRowData([
                    Text('#${c.id}'),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      CircleAvatar(radius: 14, backgroundColor: AppColors.lightYellow, child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(), style: const TextStyle(color: AppColors.darkRed, fontWeight: FontWeight.w700, fontSize: 12))),
                      const SizedBox(width: 10),
                      Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                    Text(c.email),
                    c.isAdmin ? const StatusBadge('admin') : const Text('Member'),
                  ]),
              ],
            );
          },
        ),
      ]);
}
