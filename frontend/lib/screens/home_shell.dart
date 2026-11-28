import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../realtime.dart';
import 'login_screen.dart';
import 'plan_list_screen.dart';
import 'subscription_list_screen.dart';

/// Responsive shell: bottom bar on phones, navigation rail on wide screens.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    realtime.start();
  }

  @override
  void dispose() {
    realtime.stop();
    super.dispose();
  }

  Future<void> _logout() async {
    await api.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 800;
    final pages = const [PlanListScreen(), SubscriptionListScreen()];
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(_index == 0 ? 'Tiffin Plans' : 'Subscriptions'),
        actions: [
          Center(child: Text(api.userName ?? '')),
          IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: Row(children: [
        if (wide)
          NavigationRail(
            selectedIndex: _index,
            labelType: NavigationRailLabelType.all,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationRailDestination(icon: Icon(Icons.restaurant_menu), label: Text('Plans')),
              NavigationRailDestination(icon: Icon(Icons.receipt_long), label: Text('Subscriptions')),
            ],
          ),
        Expanded(child: IndexedStack(index: _index, children: pages)),
      ]),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.restaurant_menu), label: 'Plans'),
                NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Subscriptions'),
              ],
            ),
    );
  }
}
