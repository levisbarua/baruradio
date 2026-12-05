import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/station.dart';
import 'audio_service.dart';
import 'station_service.dart';

class RadioAlarmService extends ChangeNotifier {
  static final RadioAlarmService _instance = RadioAlarmService._internal();
  factory RadioAlarmService() => _instance;

  static const MethodChannel _channel = MethodChannel('com.pulseradio.radio_app/alarm');
  static const String _enabledKey = 'pulse_alarm_enabled';
  static const String _hourKey = 'pulse_alarm_hour';
  static const String _minuteKey = 'pulse_alarm_minute';
  static const String _stationIdKey = 'pulse_alarm_station_id';
  static const String _stationNameKey = 'pulse_alarm_station_name';

  bool _enabled = false;
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);
  String _stationId = 'ke-classic-105';
  String _stationName = 'Classic 105 FM';
  Timer? _foregroundTimer;
  void Function(RadioStation station)? onAlarmTriggered;

  bool get enabled => _enabled;
  TimeOfDay get time => _time;
  String get stationId => _stationId;
  String get stationName => _stationName;

  RadioAlarmService._internal() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  Future<bool> init({void Function(RadioStation station)? onTriggered}) async {
    onAlarmTriggered = onTriggered;
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_enabledKey) ?? false;
      _time = TimeOfDay(
        hour: prefs.getInt(_hourKey) ?? 7,
        minute: prefs.getInt(_minuteKey) ?? 0,
      );
      _stationId = prefs.getString(_stationIdKey) ?? 'ke-classic-105';
      _stationName = prefs.getString(_stationNameKey) ?? 'Classic 105 FM';

      if (_enabled) {
        _armForegroundFallback();
      }

      // Check if app was cold-started by the Android AlarmManager broadcast
      final pendingStationId = await _channel.invokeMethod<String>('consumePendingAlarmStationId');
      if (pendingStationId != null && pendingStationId.isNotEmpty) {
        await _triggerStationById(pendingStationId);
        return true;
      }
      notifyListeners();
    } catch (_) {}
    return false;
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onAlarmTriggered') {
      final sid = call.arguments as String?;
      if (sid != null && sid.isNotEmpty && _enabled) {
        _foregroundTimer?.cancel();
        await _triggerStationById(sid);
      }
    }
  }

  Future<void> _triggerStationById(String sid) async {
    _foregroundTimer?.cancel();
    _enabled = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    notifyListeners();

    await StationService.loadEffectiveCuratedStations();
    final custom = await StationService.loadCustomStations();
    final favs = await StationService.loadFavorites();
    final station = StationService.findStationById(sid, [...custom, ...favs]) ??
        StationService.curatedStations.first;

    await RadioAudioManager().playStation(station);
    onAlarmTriggered?.call(station);
  }

  DateTime _nextOccurrence() {
    final now = DateTime.now();
    var scheduled = DateTime(now.year, now.month, now.day, _time.hour, _time.minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  void _armForegroundFallback() {
    _foregroundTimer?.cancel();
    if (!_enabled) return;

    final delay = _nextOccurrence().difference(DateTime.now());
    _foregroundTimer = Timer(delay, () {
      if (_enabled) {
        _triggerStationById(_stationId);
      }
    });
  }

  Future<void> setAlarm({
    required bool enabled,
    required TimeOfDay time,
    required RadioStation station,
  }) async {
    _enabled = enabled;
    _time = time;
    _stationId = station.id;
    _stationName = station.name;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, _enabled);
    await prefs.setInt(_hourKey, _time.hour);
    await prefs.setInt(_minuteKey, _time.minute);
    await prefs.setString(_stationIdKey, _stationId);
    await prefs.setString(_stationNameKey, _stationName);

    if (_enabled) {
      final nextDt = _nextOccurrence();
      _armForegroundFallback();
      try {
        await _channel.invokeMethod('scheduleAlarm', {
          'epochMs': nextDt.millisecondsSinceEpoch,
          'stationId': _stationId,
        });
      } catch (_) {}
    } else {
      _foregroundTimer?.cancel();
      try {
        await _channel.invokeMethod('cancelAlarm');
      } catch (_) {}
    }

    notifyListeners();
  }

  String formattedTime(BuildContext context) => _time.format(context);
}
