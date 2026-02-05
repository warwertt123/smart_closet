import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

class WeatherService {
  WeatherService();

  Future<WeatherInfo> fetchTodayWeather() async {
    final position = await _determinePosition();
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': position.latitude.toString(),
      'longitude': position.longitude.toString(),
      'current': 'temperature_2m,weather_code,wind_speed_10m,precipitation',
      'timezone': 'auto',
      'forecast_days': '1',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('Weather API error: ${response.statusCode}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final current = data['current'] as Map<String, dynamic>?;
    final temp = (current?['temperature_2m'] as num?)?.toDouble();
    final code = current?['weather_code'] as int?;
    final wind = (current?['wind_speed_10m'] as num?)?.toDouble() ?? 0.0;
    final precipitation = (current?['precipitation'] as num?)?.toDouble() ?? 0.0;
    if (temp == null || code == null) {
      throw Exception('Weather API response missing fields.');
    }
    return WeatherInfo(
      temperatureC: temp,
      condition: _mapOpenMeteoWeatherCode(code),
      description: _describeOpenMeteoWeatherCode(code),
      windKph: wind,
      precipitationMm: precipitation,
    );
  }

  Future<Position> _determinePosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw Exception('Location permission denied.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permission permanently denied.');
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.medium,
    ).timeout(const Duration(seconds: 10));
  }

  WeatherCondition _mapOpenMeteoWeatherCode(int code) {
    if (code == 0) return WeatherCondition.sunny;
    if (code >= 1 && code <= 3) return WeatherCondition.cloudy;
    if (code == 45 || code == 48) return WeatherCondition.cloudy;
    if (code >= 51 && code <= 67) return WeatherCondition.rainy;
    if (code >= 71 && code <= 77) return WeatherCondition.snowy;
    if (code >= 80 && code <= 82) return WeatherCondition.rainy;
    if (code == 85 || code == 86) return WeatherCondition.snowy;
    if (code >= 95 && code <= 99) return WeatherCondition.stormy;
    return WeatherCondition.cloudy;
  }

  String _describeOpenMeteoWeatherCode(int code) {
    switch (code) {
      case 0:
        return '晴朗';
      case 1:
        return '大致晴朗';
      case 2:
        return '局部多雲';
      case 3:
        return '多雲';
      case 45:
      case 48:
        return '有霧';
      case 51:
      case 53:
      case 55:
        return '毛毛雨';
      case 56:
      case 57:
        return '凍雨';
      case 61:
      case 63:
      case 65:
        return '下雨';
      case 66:
      case 67:
        return '凍雨';
      case 71:
      case 73:
      case 75:
        return '下雪';
      case 77:
        return '雪粒';
      case 80:
      case 81:
      case 82:
        return '陣雨';
      case 85:
      case 86:
        return '陣雪';
      case 95:
        return '雷雨';
      case 96:
      case 99:
        return '雷雨伴冰雹';
      default:
        return '即時天氣';
    }
  }
}
