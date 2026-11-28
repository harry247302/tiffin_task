import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_provider.dart';
import '../core/widgets/ui.dart';
import '../features/auth/screens/auth_screens.dart';
import '../features/customers/screens/customers_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/deliveries/screens/deliveries_screen.dart';
import '../features/menu/screens/menu_screen.dart';
import '../features/plans/screens/plans_screens.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/shell/screens/app_shell.dart';
import '../features/subscriptions/screens/subscriptions_screens.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  int? idOf(GoRouterState s, [String key = 'id']) => int.tryParse(s.pathParameters[key] ?? '');
  Widget notFound() => const FlatCard(child: EmptyState(icon: Icons.search_off, title: 'Page not found'));

  return GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final path = state.uri.path;
      final isAuthPage = path == '/login' || path == '/register';
      if (auth.status == AuthStatus.loading) {
        // Remember the deep link while the stored session is being restored.
        return path == '/splash' ? null : '/splash?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (auth.status == AuthStatus.signedOut) return isAuthPage ? null : '/login';
      // signed in
      if (path == '/splash') {
        final from = state.uri.queryParameters['from'];
        return (from == null || from.startsWith('/login') || from.startsWith('/register') || from == '/' || from == '/splash') ? '/dashboard' : from;
      }
      if (isAuthPage || path == '/' || path == '/admin') return '/dashboard';
      if (path.startsWith('/customers') && !(auth.user?.isAdmin ?? false)) return '/dashboard'; // UX only; backend enforces
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const Scaffold(body: LoadingIndicator())),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      ShellRoute(
        builder: (_, __, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/dashboard', builder: (_, _) => const DashboardScreen()),
          GoRoute(path: '/plans', builder: (_, _) => const PlansScreen(), routes: [
            GoRoute(path: 'new', builder: (_, _) => const PlanFormScreen()),
            GoRoute(path: ':id', builder: (_, s) => idOf(s) == null ? notFound() : PlanDetailScreen(planId: idOf(s)!), routes: [
              GoRoute(path: 'edit', builder: (_, s) => idOf(s) == null ? notFound() : PlanFormScreen(planId: idOf(s))),
            ]),
          ]),
          GoRoute(path: '/menu', builder: (_, s) => MenuScreen(key: ValueKey(s.uri.queryParameters['plan']), initialPlan: int.tryParse(s.uri.queryParameters['plan'] ?? ''))),
          GoRoute(path: '/subscriptions', builder: (_, _) => const SubscriptionsScreen(), routes: [
            GoRoute(path: 'new', builder: (_, s) => SubscriptionFormScreen(key: ValueKey(s.uri.queryParameters['plan']), planId: int.tryParse(s.uri.queryParameters['plan'] ?? ''))),
            GoRoute(path: ':id', builder: (_, s) => idOf(s) == null ? notFound() : SubscriptionDetailScreen(key: ValueKey(idOf(s)), id: idOf(s)!)),
          ]),
          GoRoute(path: '/deliveries', builder: (_, s) => DeliveriesScreen(key: ValueKey(s.uri.queryParameters['sub']), subscriptionId: int.tryParse(s.uri.queryParameters['sub'] ?? ''))),
          GoRoute(path: '/customers', builder: (_, _) => const CustomersScreen()),
          GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
        ],
      ),
    ],
    errorBuilder: (_, _) => Scaffold(body: Center(child: notFound())),
  );
});
