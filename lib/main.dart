import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/core/theme/app_theme.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = await LocalStorageService.initialize();
  final databaseService = await LocalDatabaseService.initialize();

  runApp(
    ProviderScope(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storageService),
        localDatabaseServiceProvider.overrideWithValue(databaseService),
      ],
      child: const NightWatchApp(),
    ),
  );
}

class NightWatchApp extends ConsumerStatefulWidget {
  const NightWatchApp({super.key});

  @override
  ConsumerState<NightWatchApp> createState() => _NightWatchAppState();
}

class _NightWatchAppState extends ConsumerState<NightWatchApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref.read(sensorControllerProvider.notifier).handleLifecycleChange(state);
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
