import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(authProvider).user!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PageHeader(title: 'Profile', subtitle: 'Your account details.'),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: FlatCard(
          child: Column(children: [
            Row(children: [
              CircleAvatar(radius: 28, backgroundColor: AppColors.yellow, child: Text(u.name.isEmpty ? '?' : u.name[0].toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(u.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), Text(u.email, style: const TextStyle(color: AppColors.muted))])),
            ]),
            const SizedBox(height: 16),
            const Divider(),
            InfoRow('User ID', Text('#${u.id}')),
            InfoRow('Role', Text(u.isAdmin ? 'Administrator' : 'Member')),
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerLeft, child: SecondaryButton('Logout', icon: Icons.logout, danger: true, onPressed: () => ref.read(authProvider.notifier).logout())),
          ]),
        ),
      ),
    ]);
  }
}
