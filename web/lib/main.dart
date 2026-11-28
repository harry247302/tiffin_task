import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'core/theme/app_theme.dart';
import 'routing/app_router.dart';

void main() {
  usePathUrlStrategy();
  runApp(const ProviderScope(
    retry: _noRetry, // surface errors immediately instead of silently retrying
    child: TiffinApp(),
  ));
}

Duration? _noRetry(int retryCount, Object error) => null;

class TiffinApp extends ConsumerWidget {
  const TiffinApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'TiffinHub',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: ref.watch(routerProvider),
      );
}
