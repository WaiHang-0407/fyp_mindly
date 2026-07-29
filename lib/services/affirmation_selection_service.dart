import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/affirmation.dart';
import '../models/user_location.dart';
import '../models/weather_snapshot.dart';
import '../repositories/affirmations_table_repository.dart';
import 'affirmation_cache_service.dart';
import 'gemini_service.dart';
import 'user_location_service.dart';
import 'weather_service.dart';

class SelectedAffirmation {
  final Affirmation affirmation;
  final UserLocation? location;
  final WeatherSnapshot? weather;

  const SelectedAffirmation({
    required this.affirmation,
    this.location,
    this.weather,
  });
}

typedef _LocationAndWeather = ({UserLocation? location, WeatherSnapshot? weather});

class AffirmationSelectionService {
  static const _cacheMaxAge = Duration(hours: 3);

  // Throttles the background weather-refresh check (not the Gemini call
  // itself) since HomePatientPage re-runs chooseForCurrentLogin() on every
  // tab switch back to Home — without this, that would mean a GPS fetch on
  // every single visit.
  static const _backgroundRefreshMinInterval = Duration(minutes: 20);
  static DateTime? _lastBackgroundRefreshAttempt;

  final AffirmationsTableRepository _affirmationsTable;
  final UserLocationService _locationService;
  final WeatherService _weatherService;
  final GeminiService _geminiService;
  final AffirmationCacheService _cacheService;

  AffirmationSelectionService({
    AffirmationsTableRepository? affirmationsTable,
    UserLocationService? locationService,
    WeatherService? weatherService,
    GeminiService? geminiService,
    AffirmationCacheService? cacheService,
  }) : _affirmationsTable =
           affirmationsTable ?? AffirmationsTableRepository(),
       _locationService = locationService ?? UserLocationService(),
       _weatherService = weatherService ?? WeatherService(),
       _geminiService = geminiService ?? GeminiService(),
       _cacheService = cacheService ?? AffirmationCacheService();

  /// Fast path: if today's pick is already cached, return it immediately
  /// (no location/weather/Gemini round trips on the critical path) and
  /// refresh the cache in the background for next time. Only falls back to
  /// the full location -> weather -> Gemini selection when there's no
  /// usable cache yet (e.g. first open of the day).
  Future<SelectedAffirmation?> chooseForCurrentLogin() async {
    final now = DateTime.now();
    final userId = _currentUserId();
    final date = _dateKey(now);

    final cached = await _cacheService.read();
    final isFreshForToday = cached != null &&
        cached.userId == userId &&
        cached.date == date &&
        now.difference(cached.selectedAt) <= _cacheMaxAge;

    if (isFreshForToday) {
      final affirmations = await _affirmationsTable.fetchActiveAffirmations();
      final cachedAffirmation = _findById(affirmations, cached.affirmationId);

      if (cachedAffirmation != null) {
        _maybeScheduleBackgroundRefresh(
          affirmations: affirmations,
          userId: userId,
          date: date,
          cachedWeatherCategory: cached.weatherCategory,
          now: now,
        );

        return SelectedAffirmation(affirmation: cachedAffirmation);
      }
    }

    return _selectFresh(userId: userId, date: date, now: now);
  }

  Future<SelectedAffirmation?> _selectFresh({
    required String userId,
    required String date,
    required DateTime now,
  }) async {
    // Independent work runs concurrently instead of one await after another.
    final affirmationsFuture = _affirmationsTable.fetchActiveAffirmations();
    final locationWeatherFuture = _fetchLocationAndWeather();

    final affirmations = await affirmationsFuture;
    if (affirmations.isEmpty) return null;

    final locationWeather = await locationWeatherFuture;
    final location = locationWeather.location;
    final weather = locationWeather.weather;
    final weatherCategory = weather?.category ?? 'no-weather';

    final geminiChoiceId = await _geminiService.chooseAffirmation(
      affirmations: affirmations,
      location: location,
      weather: weather,
    );
    final chosen =
        _findById(affirmations, geminiChoiceId) ??
        _fallbackChoice(affirmations, location, weather);

    await _saveChoice(
      affirmation: chosen,
      userId: userId,
      date: date,
      weatherCategory: weatherCategory,
      selectedAt: now,
    );

    return SelectedAffirmation(
      affirmation: chosen,
      location: location,
      weather: weather,
    );
  }

  void _maybeScheduleBackgroundRefresh({
    required List<Affirmation> affirmations,
    required String userId,
    required String date,
    required String cachedWeatherCategory,
    required DateTime now,
  }) {
    final lastAttempt = _lastBackgroundRefreshAttempt;
    final shouldAttempt = lastAttempt == null ||
        now.difference(lastAttempt) >= _backgroundRefreshMinInterval;
    if (!shouldAttempt) return;

    _lastBackgroundRefreshAttempt = now;
    unawaited(
      _refreshWeatherInBackground(
        affirmations: affirmations,
        userId: userId,
        date: date,
        cachedWeatherCategory: cachedWeatherCategory,
      ),
    );
  }

  /// Cheap check (location + weather only, no Gemini) run in the background
  /// after already returning a cached pick. Only calls Gemini — and only
  /// overwrites the cache — if the weather category actually changed, so
  /// this doesn't multiply Gemini usage just because the user re-opens the
  /// app a lot.
  Future<void> _refreshWeatherInBackground({
    required List<Affirmation> affirmations,
    required String userId,
    required String date,
    required String cachedWeatherCategory,
  }) async {
    try {
      final locationWeather = await _fetchLocationAndWeather();
      final weatherCategory = locationWeather.weather?.category ?? 'no-weather';
      if (weatherCategory == cachedWeatherCategory) return;

      final geminiChoiceId = await _geminiService.chooseAffirmation(
        affirmations: affirmations,
        location: locationWeather.location,
        weather: locationWeather.weather,
      );
      final chosen =
          _findById(affirmations, geminiChoiceId) ??
          _fallbackChoice(
            affirmations,
            locationWeather.location,
            locationWeather.weather,
          );

      await _saveChoice(
        affirmation: chosen,
        userId: userId,
        date: date,
        weatherCategory: weatherCategory,
        selectedAt: DateTime.now(),
      );
    } catch (_) {
      // Best-effort; the next cache-miss path will retry anyway.
    }
  }

  Future<_LocationAndWeather> _fetchLocationAndWeather() async {
    final location = await _safeLocation();
    final weather = location == null ? null : await _safeWeather(location);
    return (location: location, weather: weather);
  }

  Future<UserLocation?> _safeLocation() async {
    try {
      return await _locationService.getCurrentLocation();
    } catch (_) {
      return null;
    }
  }

  Future<WeatherSnapshot?> _safeWeather(UserLocation location) async {
    try {
      return await _weatherService.fetchCurrentWeather(location);
    } catch (_) {
      return null;
    }
  }

  Affirmation _fallbackChoice(
    List<Affirmation> affirmations,
    UserLocation? location,
    WeatherSnapshot? weather,
  ) {
    final sortedAffirmations = [...affirmations]
      ..sort((a, b) => a.id.compareTo(b.id));
    final seed = _selectionSeed(location, weather);
    final index = _positiveHash(seed) % sortedAffirmations.length;
    return sortedAffirmations[index];
  }

  Future<void> _saveChoice({
    required Affirmation affirmation,
    required String userId,
    required String date,
    required String weatherCategory,
    required DateTime selectedAt,
  }) async {
    await _cacheService.save(
      affirmationId: affirmation.id,
      userId: userId,
      date: date,
      weatherCategory: weatherCategory,
      selectedAt: selectedAt,
    );
  }

  Affirmation? _findById(List<Affirmation> affirmations, String? id) {
    if (id == null) return null;

    for (final affirmation in affirmations) {
      if (affirmation.id == id) return affirmation;
    }

    return null;
  }

  String _currentUserId() {
    return Supabase.instance.client.auth.currentUser?.id ?? 'anonymous';
  }

  String _selectionSeed(UserLocation? location, WeatherSnapshot? weather) {
    final userId = _currentUserId();
    final date = _dateKey(DateTime.now());
    final latitude = location?.latitude.toStringAsFixed(1) ?? 'no-lat';
    final longitude = location?.longitude.toStringAsFixed(1) ?? 'no-lon';
    final weatherCategory = weather?.category ?? 'no-weather';
    final weatherCode = weather?.weatherCode.toString() ?? 'no-code';

    return '$userId|$date|$latitude|$longitude|$weatherCategory|$weatherCode';
  }

  String _dateKey(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  int _positiveHash(String value) {
    var hash = 0;
    for (final codeUnit in value.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7fffffff;
    }
    return hash;
  }
}
