import 'dart:convert';
import 'dart:io';

import 'package:nightwatch/models/winter_shield_models.dart';

/// Fetches live local winter weather using Open-Meteo based on device coordinates,
/// mapping WMO weather codes and visibility into [WinterWeatherAdvisory].
class WeatherService {
  const WeatherService();

  Future<WinterWeatherAdvisory?> fetchLiveWeather({
    required double latitude,
    required double longitude,
    String? locationLabel,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'current': 'temperature_2m,weather_code,visibility',
    });

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client.getUrl(uri);
      final response = await request.close().timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      return parseOpenMeteoResponse(
        decoded,
        latitude: latitude,
        longitude: longitude,
        locationLabel: locationLabel,
      );
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// Pure parser for Open-Meteo `current` weather JSON, testable offline.
  static WinterWeatherAdvisory parseOpenMeteoResponse(
    Map<String, dynamic> json, {
    required double latitude,
    required double longitude,
    String? locationLabel,
    DateTime? now,
  }) {
    final current = json['current'] as Map<String, dynamic>? ?? const {};
    final tempC = (current['temperature_2m'] as num?)?.toDouble() ?? 15.0;
    final weatherCode = (current['weather_code'] as num?)?.toInt() ?? 0;
    final visibilityMeters =
        ((current['visibility'] as num?)?.toDouble() ?? 2000.0).round();

    final isFogCode = weatherCode == 45 || weatherCode == 48;
    final isCold = tempC <= 13.0;
    final isLowVis = visibilityMeters < 500;
    final isHazardous = isFogCode || isCold || isLowVis || weatherCode >= 51;

    final (conditionLabel, fogLevel) = _describeWmoCode(
      weatherCode,
      visibilityMeters,
    );

    final headline = isCold
        ? 'Chilly local outdoor weather (${tempC.toStringAsFixed(1)}°C)'
        : (isFogCode || isLowVis
              ? 'Reduced visibility ($fogLevel) around your area'
              : '$conditionLabel outdoors (${tempC.toStringAsFixed(1)}°C)');

    final detail = isHazardous
        ? 'Live weather near ${latitude.toStringAsFixed(2)}, ${longitude.toStringAsFixed(2)} shows ${tempC.toStringAsFixed(1)}°C with ~$visibilityMeters m visibility. Dress warmly and avoid slippery or foggy outdoor walks.'
        : 'Live weather near ${latitude.toStringAsFixed(2)}, ${longitude.toStringAsFixed(2)} shows $conditionLabel at ${tempC.toStringAsFixed(1)}°C with clear visibility.';

    final recs = <String>[
      if (isCold) 'Wear warm layers, woollen cap, and socks indoors and outdoors.',
      if (isFogCode || isLowVis)
        'Avoid outdoor walks until fog lifts; keep paths brightly lit.',
      'Drink warm water, herbal tea, or soup at regular intervals.',
      'Wear non-slip footwear when moving around tile or damp floors.',
    ];

    return WinterWeatherAdvisory(
      scenarioId: 'live_open_meteo',
      locationLabel:
          locationLabel ??
          'Local Area (${latitude.toStringAsFixed(2)}, ${longitude.toStringAsFixed(2)})',
      outdoorTempCelsius: tempC,
      conditionLabel: conditionLabel,
      fogLevel: fogLevel,
      visibilityMeters: visibilityMeters,
      isHazardousOutdoor: isHazardous,
      advisoryHeadline: headline,
      advisoryDetail: detail,
      safetyRecommendations: recs,
      dataOrigin: WeatherDataOrigin.liveApi,
      updatedAt: (now ?? DateTime.now()).toUtc(),
    );
  }

  static (String, String) _describeWmoCode(int code, int visibilityMeters) {
    if (code == 45 || code == 48) {
      return (
        'Foggy Weather',
        visibilityMeters < 200 ? 'Dense Fog' : 'Moderate Fog',
      );
    }
    if (code >= 51 && code <= 67) {
      return ('Light Rain / Drizzle', visibilityMeters < 500 ? 'Misty Rain' : 'Clear');
    }
    if (code >= 71 && code <= 77) {
      return ('Cold Snow / Sleet', 'Low Visibility');
    }
    if (code >= 80) {
      return ('Showers / Stormy', 'Reduced Visibility');
    }
    if (code == 2 || code == 3) {
      return (
        'Partly Cloudy / Cool',
        visibilityMeters < 600 ? 'Light Mist' : 'Clear Visibility',
      );
    }
    return (
      'Clear Sky',
      visibilityMeters < 600 ? 'Light Mist' : 'Clear Visibility',
    );
  }
}
