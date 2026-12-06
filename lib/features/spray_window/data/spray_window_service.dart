import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weedguard/core/constants/app_constants.dart';
import 'package:weedguard/core/services/notification_service.dart';

enum SpraySuitability { optimal, caution, dangerous }

class SprayWindowAnalysis {
  final int sprayScore; // 0 to 100
  final SpraySuitability suitability;
  final String statusTitle;
  final String description;
  final double windSpeedKmh;
  final double temperatureC;
  final int humidityPercent;
  final int rainProbability;
  final String recommendedTimeWindow;
  final List<String> advisories;
  final String? cropAdvice;
  final String? weedAdvice;
  final String? locationLabel;

  const SprayWindowAnalysis({
    required this.sprayScore,
    required this.suitability,
    required this.statusTitle,
    required this.description,
    required this.windSpeedKmh,
    required this.temperatureC,
    required this.humidityPercent,
    required this.rainProbability,
    required this.recommendedTimeWindow,
    required this.advisories,
    this.cropAdvice,
    this.weedAdvice,
    this.locationLabel,
  });
}

class SprayWindowService {
  static ({double maxTemp, double maxWind, String preferredHours, String cropNote})
      _cropProfile(String? cropType) {
    final c = (cropType ?? '').trim().toLowerCase();
    if (c.contains('onion') ||
        c.contains('tomato') ||
        c.contains('chilli') ||
        c.contains('vegetable') ||
        c.contains('potato')) {
      return (
        maxTemp: 28.0,
        maxWind: 10.0,
        preferredHours: '6:00 AM – 8:30 AM or 4:30 PM – 6:30 PM',
        cropNote:
            '${cropType ?? 'Vegetable'} foliage is sensitive to sun scorch; spray in cool morning/evening with low drift.',
      );
    }
    if (c.contains('rice') || c.contains('paddy')) {
      return (
        maxTemp: 30.0,
        maxWind: 11.0,
        preferredHours: '6:30 AM – 9:30 AM (ensure 4+ hrs rain-free)',
        cropNote:
            'Paddy requires calm wind and a rainfast window so herbicide stays on target rather than washing into standing water.',
      );
    }
    if (c.contains('sugarcane') || c.contains('maize') || c.contains('cotton')) {
      return (
        maxTemp: 31.5,
        maxWind: 12.0,
        preferredHours: '6:00 AM – 9:30 AM or 4:00 PM – 6:30 PM',
        cropNote:
            '${cropType ?? 'Row crop'} tolerates moderate warmth, but keep boom low (<50 cm) when wind rises above 10 km/h.',
      );
    }
    if (c.contains('wheat') || c.contains('soybean') || c.contains('pulses') || c.contains('groundnut') || c.contains('sunflower')) {
      return (
        maxTemp: 30.0,
        maxWind: 11.0,
        preferredHours: '6:30 AM – 9:00 AM or 4:30 PM – 6:15 PM',
        cropNote:
            '${cropType ?? 'Field crop'} absorbs foliar treatments best during mild morning or late-afternoon humidity.',
      );
    }
    return (
      maxTemp: 30.0,
      maxWind: 12.0,
      preferredHours: '6:00 AM – 9:00 AM or 4:00 PM – 6:30 PM',
      cropNote:
          'Spray during calm morning or late afternoon hours for optimal leaf retention and minimal crop stress.',
    );
  }

  static String? _weedTimingAdvice(List<String> weeds) {
    if (weeds.isEmpty) return null;
    final joined = weeds.join(', ');
    final lower = joined.toLowerCase();
    if (lower.contains('sedge') ||
        lower.contains('cyperus') ||
        lower.contains('nutgrass')) {
      return 'Target $joined with systemic treatment during active morning translocation (6:30–9:00 AM) at 50–75% humidity.';
    }
    if (lower.contains('broadleaf') ||
        lower.contains('parthenium') ||
        lower.contains('amaranthus') ||
        lower.contains('pigweed')) {
      return 'Apply spot spray directly onto young $joined leaves when dew has dried and wind is calm (<10 km/h).';
    }
    return 'Spot-spray detected weeds ($joined) during open-stomata hours (6:30–9:00 AM or 4:30–6:30 PM) for maximum uptake.';
  }

  static SprayWindowAnalysis calculateSuitability({
    double windSpeed = 6.5, // km/h
    double temperature = 27.0, // °C
    int humidity = 58, // %
    int rainChance = 10, // %
    String? cropType,
    List<String> weeds = const [],
    String? locationName,
    String? forecastBestWindow,
  }) {
    final profile = _cropProfile(cropType);
    int score = 100;
    final List<String> advisories = [];

    if (windSpeed > profile.maxWind + 2) {
      score -= 40;
      advisories.add(
          'High wind speed (${windSpeed.toStringAsFixed(1)} km/h): High drift risk for ${cropType ?? 'crops'}.');
    } else if (windSpeed < 2.5) {
      score -= 15;
      advisories.add('Stagnant air: Potential temperature inversion trap.');
    } else {
      advisories.add(
          'Gentle breeze (${windSpeed.toStringAsFixed(1)} km/h): Optimal droplet settling.');
    }

    if (temperature > profile.maxTemp) {
      score -= 30;
      advisories.add(
          'High temperature (${temperature.toStringAsFixed(1)}°C): Risk of droplet evaporation & leaf scorch for ${cropType ?? 'crop'}.');
    } else if (temperature < 15) {
      score -= 20;
      advisories.add(
          'Cool temperature (${temperature.toStringAsFixed(1)}°C): Slower weed herbicide uptake.');
    } else {
      advisories.add(
          'Favorable temperature (${temperature.toStringAsFixed(1)}°C): Good foliar absorption.');
    }

    if (humidity < 40) {
      score -= 15;
      advisories.add('Low humidity ($humidity%): Faster droplet evaporation.');
    }

    if (rainChance > 40) {
      score -= 45;
      advisories.add(
          'High rain forecast ($rainChance%): Herbicide wash-off risk within 3 hours.');
    } else {
      advisories.add('Low rain risk ($rainChance%): Good rainfastness expected.');
    }

    score = score.clamp(0, 100);

    SpraySuitability suitability;
    String statusTitle;
    String description;

    if (score >= 75) {
      suitability = SpraySuitability.optimal;
      statusTitle = 'OPTIMAL SPRAY WINDOW';
      description =
          'Weather conditions are ideal${locationName != null ? ' in $locationName' : ''}. Minimal drift risk and strong leaf absorption.';
    } else if (score >= 45) {
      suitability = SpraySuitability.caution;
      statusTitle = 'MODERATE SPRAY CONDITIONS';
      description =
          'Use coarse flat-fan nozzles, keep boom low, and prefer the recommended spray window.';
    } else {
      suitability = SpraySuitability.dangerous;
      statusTitle = 'DO NOT SPRAY NOW';
      description =
          'Adverse weather conditions${locationName != null ? ' in $locationName' : ''}. Wait for the next optimal window.';
    }

    final windowText = forecastBestWindow ??
        (suitability == SpraySuitability.optimal
            ? 'Optimal now • Next window: ${profile.preferredHours}'
            : 'Best window: ${profile.preferredHours}');

    return SprayWindowAnalysis(
      sprayScore: score,
      suitability: suitability,
      statusTitle: statusTitle,
      description: description,
      windSpeedKmh: windSpeed,
      temperatureC: temperature,
      humidityPercent: humidity,
      rainProbability: rainChance,
      recommendedTimeWindow: windowText,
      advisories: advisories,
      cropAdvice: cropType != null && cropType.isNotEmpty ? profile.cropNote : null,
      weedAdvice: _weedTimingAdvice(weeds),
      locationLabel: locationName,
    );
  }

  /// Fetches the next 24h OpenWeatherMap 3-hour forecast and returns the best
  /// upcoming spray slot label + score for the given crop and coordinates.
  static Future<({String windowLabel, int score})?> findNextBestForecastSlot({
    required double lat,
    required double lon,
    String? cropType,
  }) async {
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
      final req = await client.getUrl(Uri.parse(
        'https://api.openweathermap.org/data/2.5/forecast?lat=$lat&lon=$lon&appid=${AppConstants.openWeatherApiKey}&units=metric&cnt=8',
      ));
      final res = await req.close();
      if (res.statusCode != 200) {
        client.close();
        return null;
      }
      final body = await res.transform(utf8.decoder).join();
      client.close();

      final json = jsonDecode(body) as Map<String, dynamic>;
      final list = (json['list'] as List?) ?? [];
      if (list.isEmpty) return null;

      int bestScore = -1;
      String? bestLabel;

      for (final rawSlot in list) {
        final slot = rawSlot as Map<String, dynamic>;
        final dtSec = (slot['dt'] as num?)?.toInt();
        if (dtSec == null) continue;
        final dt = DateTime.fromMillisecondsSinceEpoch(dtSec * 1000).toLocal();
        final main = slot['main'] as Map<String, dynamic>?;
        final wind = slot['wind'] as Map<String, dynamic>?;
        final pop = ((slot['pop'] as num?)?.toDouble() ?? 0.0) * 100.0;

        final temp = (main?['temp'] as num?)?.toDouble() ?? 26.0;
        final humidity = (main?['humidity'] as num?)?.toInt() ?? 60;
        final windKmh = ((wind?['speed'] as num?)?.toDouble() ?? 2.0) * 3.6;

        final analysis = calculateSuitability(
          windSpeed: windKmh,
          temperature: temp,
          humidity: humidity,
          rainChance: pop.round(),
          cropType: cropType,
        );

        // Prefer morning (5-10) or late afternoon/evening (15-19) hours
        int adjusted = analysis.sprayScore;
        if ((dt.hour >= 5 && dt.hour <= 10) || (dt.hour >= 15 && dt.hour <= 19)) {
          adjusted += 10;
        }
        if (adjusted > bestScore) {
          bestScore = adjusted;
          final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
          final amPm = dt.hour >= 12 ? 'PM' : 'AM';
          final dayTag = dt.day == DateTime.now().day ? 'Today' : 'Tomorrow';
          bestLabel =
              '$dayTag $hour12:00 $amPm (${temp.round()}°C, Wind ${windKmh.toStringAsFixed(0)} km/h, Rain ${pop.round()}%)';
        }
      }

      if (bestLabel == null) return null;
      return (windowLabel: bestLabel, score: bestScore.clamp(0, 100));
    } catch (e) {
      debugPrint('[SprayWindowService] Forecast lookup failed: $e');
      return null;
    }
  }
}

/// Persists user's Spray Alert configuration and monitors live weather, location,
/// crop, and detected weeds to notify the user at the best spray time.
class SprayAlertMonitor {
  static const String _kEnabled = 'spray_alert_enabled';
  static const String _kCrop = 'spray_alert_crop';
  static const String _kWeeds = 'spray_alert_weeds';
  static const String _kLocation = 'spray_alert_location';
  static const String _kLat = 'spray_alert_lat';
  static const String _kLon = 'spray_alert_lon';
  static const String _kLastNotifiedAt = 'spray_alert_last_notified_at';

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kEnabled) ?? false;
  }

  static Future<void> disableAlert() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kEnabled, false);
  }

  /// Activates spray monitoring for the given crop, weeds, location, and weather,
  /// and sends an immediate notification with the best spray window details.
  static Future<SprayWindowAnalysis> enableAndNotify({
    required double windSpeedKmh,
    required double temperatureC,
    required int humidityPercent,
    required int rainChance,
    required String cropType,
    required List<String> weeds,
    required String locationName,
    double? lat,
    double? lon,
    required String languageCode,
  }) async {
    String? forecastBest;
    if (lat != null && lon != null) {
      final slot = await SprayWindowService.findNextBestForecastSlot(
        lat: lat,
        lon: lon,
        cropType: cropType,
      );
      forecastBest = slot?.windowLabel;
    }

    final analysis = SprayWindowService.calculateSuitability(
      windSpeed: windSpeedKmh,
      temperature: temperatureC,
      humidity: humidityPercent,
      rainChance: rainChance,
      cropType: cropType,
      weeds: weeds,
      locationName: locationName,
      forecastBestWindow: forecastBest,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kEnabled, true);
    await prefs.setString(_kCrop, cropType);
    await prefs.setStringList(_kWeeds, weeds);
    await prefs.setString(_kLocation, locationName);
    if (lat != null) await prefs.setDouble(_kLat, lat);
    if (lon != null) await prefs.setDouble(_kLon, lon);
    await prefs.setString(_kLastNotifiedAt, DateTime.now().toIso8601String());

    final weedText = weeds.isNotEmpty ? weeds.join(', ') : (languageCode == 'kn' ? 'ಸಾಮಾನ್ಯ ಕಳೆಗಳು' : (languageCode == 'hi' ? 'सामान्य खरपतवार' : 'detected weeds'));

    final String title;
    final String body;
    if (languageCode == 'kn') {
      title = '⏰ ಸಿಂಪರಣಾ ಎಚ್ಚರಿಕೆ ಸಕ್ರಿಯ: $cropType ($locationName)';
      body =
          '$weedText ನಿಯಂತ್ರಣಕ್ಕೆ ಉತ್ತಮ ಸಮಯ: ${analysis.recommendedTimeWindow}. '
          'ತಾಪಮಾನ ${temperatureC.round()}°C, ಗಾಳಿ ${windSpeedKmh.toStringAsFixed(1)} km/h, ಮಳೆ $rainChance%. '
          'ಸಿಂಪರಣಾ ಅಂಕ: ${analysis.sprayScore}%.';
    } else if (languageCode == 'hi') {
      title = '⏰ छिड़काव अलर्ट सक्रिय: $cropType ($locationName)';
      body =
          '$weedText के लिए सर्वोत्तम समय: ${analysis.recommendedTimeWindow}। '
          'तापमान ${temperatureC.round()}°C, हवा ${windSpeedKmh.toStringAsFixed(1)} km/h, बारिश $rainChance%। '
          'स्कोर: ${analysis.sprayScore}%।';
    } else {
      title = '⏰ Spray Alert Set: $cropType • $locationName';
      body =
          'Monitoring $weedText. Best spray window: ${analysis.recommendedTimeWindow}. '
          'Weather: ${temperatureC.round()}°C, Wind ${windSpeedKmh.toStringAsFixed(1)} km/h, Rain $rainChance% (Score ${analysis.sprayScore}%).';
    }

    await NotificationService.showNotification(
      title: title,
      body: body,
      category: 'spray_window',
    );

    return analysis;
  }

  /// Checks live weather for the saved alert location/crop/weeds when the app
  /// opens or refreshes, and notifies if an optimal spray window is active
  /// (throttled to at most once every 6 hours).
  static Future<void> checkAndNotifyIfDue({
    double? currentLat,
    double? currentLon,
    String? currentLocationName,
    double? currentWindKmh,
    double? currentTempC,
    int? currentHumidity,
    int? currentRainChance,
    String languageCode = 'en',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(_kEnabled) ?? false)) return;

      final lastStr = prefs.getString(_kLastNotifiedAt);
      if (lastStr != null) {
        final lastDt = DateTime.tryParse(lastStr);
        if (lastDt != null && DateTime.now().difference(lastDt).inHours < 6) {
          return;
        }
      }

      final crop = prefs.getString(_kCrop) ?? 'Crop';
      final weeds = prefs.getStringList(_kWeeds) ?? const [];
      final location = currentLocationName ?? prefs.getString(_kLocation) ?? 'Your field';
      final lat = currentLat ?? prefs.getDouble(_kLat);
      final lon = currentLon ?? prefs.getDouble(_kLon);

      final wind = currentWindKmh ?? 6.5;
      final temp = currentTempC ?? 26.0;
      final hum = currentHumidity ?? 60;
      final rain = currentRainChance ?? 10;

      String? forecastBest;
      if (lat != null && lon != null) {
        final slot = await SprayWindowService.findNextBestForecastSlot(
          lat: lat,
          lon: lon,
          cropType: crop,
        );
        forecastBest = slot?.windowLabel;
      }

      final analysis = SprayWindowService.calculateSuitability(
        windSpeed: wind,
        temperature: temp,
        humidity: hum,
        rainChance: rain,
        cropType: crop,
        weeds: weeds,
        locationName: location,
        forecastBestWindow: forecastBest,
      );

      if (analysis.suitability == SpraySuitability.optimal) {
        await prefs.setString(_kLastNotifiedAt, DateTime.now().toIso8601String());
        final weedLabel = weeds.isNotEmpty ? weeds.join(', ') : 'weeds';
        final title = languageCode == 'kn'
            ? '🌿 ಈಗ ಸಿಂಪರಣೆಗೆ ಉತ್ತಮ ಸಮಯ: $crop ($location)'
            : (languageCode == 'hi'
                ? '🌿 छिड़काव का उत्तम समय: $crop ($location)'
                : '🌿 Best Time to Spray Now: $crop • $location');
        final body = languageCode == 'kn'
            ? '$weedLabel ನಿಯಂತ್ರಣಕ್ಕೆ ಹವಾಮಾನ ಸೂಕ್ತವಾಗಿದೆ (${temp.round()}°C, ಗಾಳಿ ${wind.toStringAsFixed(1)} km/h). ${analysis.recommendedTimeWindow}.'
            : (languageCode == 'hi'
                ? '$weedLabel के नियंत्रण के लिए मौसम अनुकूल है (${temp.round()}°C, हवा ${wind.toStringAsFixed(1)} km/h)। ${analysis.recommendedTimeWindow}।'
                : 'Ideal weather for $weedLabel control (${temp.round()}°C, Wind ${wind.toStringAsFixed(1)} km/h, Rain $rain%). ${analysis.recommendedTimeWindow}.');

        await NotificationService.showNotification(
          title: title,
          body: body,
          category: 'spray_window',
        );
      }
    } catch (e) {
      debugPrint('[SprayAlertMonitor] checkAndNotifyIfDue error: $e');
    }
  }
}
