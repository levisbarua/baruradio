import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/station.dart';

class PlayedTrack {
  final String id;
  final String title;
  final String stationId;
  final String stationName;
  final String streamUrl;
  final DateTime playedAt;

  const PlayedTrack({
    required this.id,
    required this.title,
    required this.stationId,
    required this.stationName,
    required this.streamUrl,
    required this.playedAt,
  });

  /// Splits `"Artist - Track"` when possible; otherwise returns the full title.
  String get displayTrack {
    final idx = title.indexOf(' - ');
    if (idx > 0 && idx + 3 < title.length) {
      return title.substring(idx + 3).trim();
    }
    return title;
  }

  String? get displayArtist {
    final idx = title.indexOf(' - ');
    if (idx > 0 && idx + 3 < title.length) {
      final artist = title.substring(0, idx).trim();
      return artist.isNotEmpty ? artist : null;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'stationId': stationId,
        'stationName': stationName,
        'streamUrl': streamUrl,
        'playedAt': playedAt.toIso8601String(),
      };

  factory PlayedTrack.fromJson(Map<String, dynamic> json) {
    return PlayedTrack(
      id: json['id'] as String? ?? 'trk-${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? '',
      stationId: json['stationId'] as String? ?? '',
      stationName: json['stationName'] as String? ?? 'Baruradio',
      streamUrl: json['streamUrl'] as String? ?? '',
      playedAt: DateTime.tryParse(json['playedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class PlayedTracksService extends ChangeNotifier {
  static final PlayedTracksService _instance = PlayedTracksService._internal();
  factory PlayedTracksService() => _instance;
  PlayedTracksService._internal();

  static const String _storageKey = 'baruradio_played_tracks';
  static const int maxTracks = 100;

  List<PlayedTrack> _tracks = [];
  bool _initialized = false;

  List<PlayedTrack> get tracks => List.unmodifiable(_tracks);

  static bool isMeaningfulTitle(String raw) {
    final cleaned = raw.trim();
    if (cleaned.length < 3) return false;
    final lower = cleaned.toLowerCase();
    const ignored = {
      '-',
      '--',
      'unknown',
      'unknown artist',
      'unknown - unknown',
      'live',
      'stream',
      'null',
      'n/a',
    };
    return !ignored.contains(lower);
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List;
        _tracks = list
            .map((e) => PlayedTrack.fromJson(e as Map<String, dynamic>))
            .where((t) => isMeaningfulTitle(t.title))
            .take(maxTracks)
            .toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> recordTrack({
    required String title,
    required RadioStation station,
    DateTime? at,
  }) async {
    final clean = title.trim();
    if (!isMeaningfulTitle(clean)) return false;

    // Avoid duplicating the exact same track back-to-back on the same station.
    if (_tracks.isNotEmpty) {
      final latest = _tracks.first;
      if (latest.stationId == station.id &&
          latest.title.toLowerCase() == clean.toLowerCase()) {
        return false;
      }
    }

    final timestamp = at ?? DateTime.now();
    final entry = PlayedTrack(
      id: 'trk-${timestamp.microsecondsSinceEpoch}',
      title: clean,
      stationId: station.id,
      stationName: station.name,
      streamUrl: station.streamUrl,
      playedAt: timestamp,
    );

    _tracks = [entry, ..._tracks].take(maxTracks).toList();
    notifyListeners();
    await _persist();
    return true;
  }

  Future<void> clearHistory() async {
    _tracks = [];
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_tracks.map((t) => t.toJson()).toList()),
      );
    } catch (_) {}
  }
}
