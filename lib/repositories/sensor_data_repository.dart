import 'package:nightwatch/repositories/sensor_reading_repository.dart';

export 'package:nightwatch/repositories/sensor_reading_repository.dart';

/// Semantic alias matching the NightWatch Phase 4 pipeline specification:
/// `SensorService -> SensorReadingModel -> SensorDataRepository -> Local Storage -> JsonExportService`.
typedef SensorDataRepository = SensorReadingRepository;
