import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/configuration/app_config.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';

/// Application configuration provider.
final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.development;
});

/// Local storage service provider overridden at app bootstrap in [main].
final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  throw UnimplementedError(
    'localStorageServiceProvider must be overridden before runApp.',
  );
});

/// Structured Hive database service provider overridden at app bootstrap in [main].
///
/// Falls back to an in-memory bucket store when UI-only tests omit DB overrides.
final localDatabaseServiceProvider = Provider<LocalDatabaseService>((ref) {
  return LocalDatabaseService.inMemory();
});
