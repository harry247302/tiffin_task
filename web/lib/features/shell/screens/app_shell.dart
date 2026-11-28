import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/data/realtime.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';

class _NavItem {
  final String label, path;
  final IconData icon;
  final bool adminOnly;
  const _NavItem(this.label, this.path, this.icon, {this.adminOnly = false});
}

const _items = [
  _NavItem('Dashboard', '/dashboard', Icons.dashboard_outlined),
  _NavItem('Tiffin Plans', '/plans', Icons.restaurant_menu_outlined),
  _NavItem('Menu Management', '/menu', Icons.calendar_view_week_outlined),
  _NavItem('Subscriptions', '/subscriptions', Icons.receipt_long_outlined),
  _NavItem('Deliveries', '/deliveries', Icons.local_shipping_outlined),
  _NavItem('Customers', '/customers', Icons.people_outline, adminOnly: true),
  _NavItem('Profile', '/profile', Icons.person_outline),
];

class AppShell extends ConsumerStatefulWidget {
  final Widget child;
  const AppShell({super.key, required this.child});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((a) => a.user))!;
    final live = ref.watch(realtimeProvider); // also keeps the WebSocket alive
    final path = GoRouterState.of(context).uri.path;
    final items = _items.where((i) => !i.adminOnly || user.isAdmin).toList();
    final desktop = isDesktop(context);

    Widget sidebar({required bool collapsed, bool inDrawer = false}) => _Sidebar(
          items: items,
          path: path,
          collapsed: collapsed,
          onNavigate: (p) {
            if (inDrawer) Navigator.pop(context);
            context.go(p);
          },
          onLogout: () => ref.read(authProvider.notifier).logout(),
        );

    return Scaffold(
      drawer: desktop ? null : Drawer(width: 264, child: sidebar(collapsed: false, inDrawer: true)),
      body: Row(children: [
        if (desktop) sidebar(collapsed: _collapsed),
        Expanded(
          child: Column(children: [
            _Header(
              user: user,
              live: live,
              path: path,
              showMenu: !desktop,
              onToggle: desktop ? () => setState(() => _collapsed = !_collapsed) : null,
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: Padding(
                      padding: EdgeInsets.all(isMobile(context) ? 16 : 28),
                      child: SizedBox(width: double.infinity, child: widget.child),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final List<_NavItem> items;
  final String path;
  final bool collapsed;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLogout;
  const _Sidebar({required this.items, required this.path, required this.collapsed, required this.onNavigate, required this.onLogout});

  bool _selected(_NavItem i) => path == i.path || path.startsWith('${i.path}/');

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String text, VoidCallback onTap, {bool selected = false, Color? color}) {
      final fg = selected ? AppColors.darkRed : (color ?? AppColors.text);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Tooltip(
          message: collapsed ? text : '',
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onTap,
            child: Container(
              height: 42,
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
              decoration: BoxDecoration(
                color: selected ? AppColors.lightYellow : null,
                borderRadius: BorderRadius.circular(6),
                border: selected ? const Border(left: BorderSide(color: AppColors.red, width: 3)) : null,
              ),
              child: Row(mainAxisAlignment: collapsed ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
                Icon(icon, size: 20, color: fg),
                if (!collapsed) ...[
                  const SizedBox(width: 12),
                  Expanded(child: Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w500))),
                ],
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      width: collapsed ? 72 : 252,
      decoration: const BoxDecoration(color: AppColors.white, border: Border(right: BorderSide(color: AppColors.border))),
      child: SafeArea(
        child: Column(children: [
          Container(
            height: 64,
            alignment: collapsed ? Alignment.center : Alignment.centerLeft,
            padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 18),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(6)),
                child: const Icon(Icons.lunch_dining, color: AppColors.yellow, size: 20),
              ),
              if (!collapsed) ...[
                const SizedBox(width: 10),
                const Text('Tiffin', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const Text('Hub', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.red)),
              ],
            ]),
          ),
          const Divider(),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(children: [for (final i in items) tile(i.icon, i.label, () => onNavigate(i.path), selected: _selected(i))]),
          ),
          const Divider(),
          const SizedBox(height: 8),
          tile(Icons.logout, 'Logout', onLogout, color: AppColors.red),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

String _crumb(String path) {
  const names = {
    'dashboard': 'Dashboard',
    'plans': 'Tiffin Plans',
    'menu': 'Menu Management',
    'subscriptions': 'Subscriptions',
    'deliveries': 'Deliveries',
    'customers': 'Customers',
    'profile': 'Profile',
    'new': 'New',
    'edit': 'Edit',
  };
  return path.split('/').where((s) => s.isNotEmpty).map((s) => names[s] ?? '#$s').join('  /  ');
}

class _Header extends StatelessWidget {
  final AppUser user;
  final bool live, showMenu;
  final String path;
  final VoidCallback? onToggle;
  const _Header({required this.user, required this.live, required this.path, required this.showMenu, this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(color: AppColors.white, border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(children: [
        if (showMenu)
          Builder(builder: (c) => IconButton(tooltip: 'Menu', icon: const Icon(Icons.menu), onPressed: () => Scaffold.of(c).openDrawer()))
        else
          IconButton(tooltip: 'Collapse sidebar', icon: const Icon(Icons.menu_open), onPressed: onToggle),
        const SizedBox(width: 4),
        Expanded(child: Text(_crumb(path), overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500))),
        Tooltip(
          message: live ? 'Live updates connected' : 'Reconnecting to live updates…',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
                color: live ? AppColors.green.withValues(alpha: 0.1) : AppColors.lightYellow, borderRadius: BorderRadius.circular(4)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.circle, size: 8, color: live ? AppColors.green : AppColors.orange),
              if (!isMobile(context)) ...[
                const SizedBox(width: 6),
                Text(live ? 'Live' : 'Offline', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ]),
          ),
        ),
        const SizedBox(width: 8),
        Consumer(
          builder: (context, ref, _) => PopupMenuButton<String>(
            tooltip: 'Account',
            offset: const Offset(0, 48),
            onSelected: (v) {
              if (v == 'profile') context.go('/profile');
              if (v == 'logout') ref.read(authProvider.notifier).logout();
            },
            itemBuilder: (_) => [
              PopupMenuItem(enabled: false, child: Text(user.email, style: const TextStyle(color: AppColors.muted))),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'profile', child: Text('My profile')),
              const PopupMenuItem(value: 'logout', child: Text('Logout')),
            ],
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.yellow,
                  child: Text(user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
                      style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w700)),
                ),
                if (!isMobile(context)) ...[
                  const SizedBox(width: 8),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(user.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    Text(user.isAdmin ? 'Administrator' : 'Member', style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                  ]),
                  const Icon(Icons.arrow_drop_down),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
