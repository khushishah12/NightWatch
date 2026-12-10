import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/core/theme/app_theme.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/storage/local_storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = await LocalStorageService.initialize();

  runApp(
    ProviderScope(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storageService),
      ],
      child: const NightWatchApp(),
    ),
  );
}

class NightWatchApp extends ConsumerWidget {
  const NightWatchApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
