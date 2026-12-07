import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/station.dart';

class RecordedClip {
  final File file;
  final String displayName;
  final int sizeBytes;
  final DateTime modifiedAt;

  const RecordedClip({
    required this.file,
    required this.displayName,
    required this.sizeBytes,
    required this.modifiedAt,
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class RecordingService extends ChangeNotifier {
  static final RecordingService _instance = RecordingService._internal();
  factory RecordingService() => _instance;
  RecordingService._internal();

  static const MethodChannel _storageChannel = MethodChannel('com.pulseradio.radio_app/storage');

  bool _isRecording = false;
  RadioStation? _recordingStation;
  DateTime? _recordingStart;
  int _recordedBytes = 0;
  String? _errorMessage;
  Timer? _ticker;
  http.Client? _client;
  IOSink? _sink;
  File? _activeFile;
  List<RecordedClip> _clips = [];
  int _recordingGeneration = 0;
  Future<RecordedClip?>? _stoppingFuture;

  // Direct audio URL download state
  bool _isDownloadingAudio = false;
  double _downloadProgress = 0.0;
  String _downloadStatus = '';
  String? _downloadError;

  bool get isRecording => _isRecording;
  RadioStation? get recordingStation => _recordingStation;
  int get recordedBytes => _recordedBytes;
  String? get errorMessage => _errorMessage;
  List<RecordedClip> get clips => _clips;
  bool get isDownloadingAudio => _isDownloadingAudio;
  double get downloadProgress => _downloadProgress;
  String get downloadStatus => _downloadStatus;
  String? get downloadError => _downloadError;

  Duration get recordingDuration => _recordingStart != null
      ? DateTime.now().difference(_recordingStart!)
      : Duration.zero;

  Future<Directory> _getRecordingsDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/recordings');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> loadRecordings() async {
    try {
      final dir = await _getRecordingsDir();
      final entries = await dir.list().toList();
      final loaded = <RecordedClip>[];

      for (final entity in entries) {
        if (entity is File) {
          final stat = await entity.stat();
          if (stat.size <= 0) continue;
          final rawName = entity.uri.pathSegments.isNotEmpty
              ? entity.uri.pathSegments.last
              : 'recording';
          final cleanTitle = rawName
              .replaceAll(RegExp(r'\.(mp3|aac|m4a|ogg|wav|ts)$', caseSensitive: false), '')
              .replaceAll('_', ' ');
          loaded.add(
            RecordedClip(
              file: entity,
              displayName: cleanTitle,
              sizeBytes: stat.size,
              modifiedAt: stat.modified,
            ),
          );
        }
      }

      loaded.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      _clips = loaded;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> startRecording(RadioStation station) async {
    if (_stoppingFuture != null) {
      await _stoppingFuture;
    }
    if (_isRecording) {
      await stopRecording();
    }

    final recGen = ++_recordingGeneration;
    _errorMessage = null;
    _recordedBytes = 0;
    _recordingStation = station;
    _recordingStart = DateTime.now();
    _isRecording = true;
    notifyListeners();

    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
    });

    try {
      final dir = await _getRecordingsDir();
      if (recGen != _recordingGeneration || !_isRecording) return;
      final safeName = station.name
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';

      final isHls = station.streamUrl.toLowerCase().contains('.m3u8');
      final ext = isHls ? 'ts' : (station.streamUrl.toLowerCase().contains('aac') ? 'aac' : 'mp3');
      _activeFile = File('${dir.path}/${safeName.isEmpty ? 'Radio' : safeName}_$stamp.$ext');
      _sink = _activeFile!.openWrite();
      _client = http.Client();

      if (isHls) {
        unawaited(_recordHlsStream(station.streamUrl, recGen));
      } else {
        unawaited(_recordDirectStream(station.streamUrl, recGen));
      }
    } catch (e) {
      if (recGen == _recordingGeneration) {
        _errorMessage = 'Could not start recording: $e';
        await stopRecording();
      }
    }
  }

  Future<void> _recordDirectStream(String url, int recGen) async {
    try {
      final request = http.Request('GET', Uri.parse(url));
      request.headers['User-Agent'] = 'Baruradio/1.0';
      // Do not request ICY inline metadata so audio file stays pure MP3/AAC
      request.headers['Icy-MetaData'] = '0';

      final client = _client;
      if (client == null || recGen != _recordingGeneration) return;
      final response = await client.send(request).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      await for (final chunk in response.stream) {
        final sink = _sink;
        if (!_isRecording || recGen != _recordingGeneration || sink == null) break;
        sink.add(chunk);
        _recordedBytes += chunk.length;
      }
    } catch (e) {
      if (_isRecording && recGen == _recordingGeneration) {
        _errorMessage = 'Recording interrupted: $e';
        await stopRecording();
      }
    }
  }

  Future<void> _recordHlsStream(String playlistUrl, int recGen) async {
    final seenSegments = <String>{};
    try {
      String targetUrl = playlistUrl;

      while (_isRecording && recGen == _recordingGeneration) {
        final client = _client;
        if (client == null) break;
        final resp = await client
            .get(Uri.parse(targetUrl), headers: {'User-Agent': 'Baruradio/1.0'})
            .timeout(const Duration(seconds: 10));
        if (!_isRecording || recGen != _recordingGeneration) break;
        if (resp.statusCode != 200) {
          throw Exception('HLS HTTP ${resp.statusCode}');
        }

        final lines = resp.body.split(RegExp(r'\r?\n')).map((l) => l.trim()).toList();
        if (lines.any((l) => l.startsWith('#EXT-X-STREAM-INF'))) {
          final nextUriLine = lines.firstWhere(
            (l) => l.isNotEmpty && !l.startsWith('#'),
            orElse: () => '',
          );
          if (nextUriLine.isNotEmpty) {
            targetUrl = Uri.parse(targetUrl).resolve(nextUriLine).toString();
            continue;
          }
        }

        final segmentLines = lines.where((l) => l.isNotEmpty && !l.startsWith('#')).toList();
        for (final seg in segmentLines) {
          if (!_isRecording || recGen != _recordingGeneration) break;
          final segUrl = Uri.parse(targetUrl).resolve(seg).toString();
          if (seenSegments.contains(segUrl)) continue;
          seenSegments.add(segUrl);
          if (seenSegments.length > 100) {
            seenSegments.remove(seenSegments.first);
          }

          final activeClient = _client;
          if (activeClient == null || recGen != _recordingGeneration) break;
          final segResp = await activeClient
              .get(Uri.parse(segUrl), headers: {'User-Agent': 'Baruradio/1.0'})
              .timeout(const Duration(seconds: 10));
          final sink = _sink;
          if (!_isRecording || recGen != _recordingGeneration || sink == null) break;
          if (segResp.statusCode == 200 && segResp.bodyBytes.isNotEmpty) {
            sink.add(segResp.bodyBytes);
            _recordedBytes += segResp.bodyBytes.length;
          }
        }

        await Future.delayed(const Duration(seconds: 3));
      }
    } catch (e) {
      if (_isRecording && recGen == _recordingGeneration) {
        _errorMessage = 'HLS recording interrupted: $e';
        await stopRecording();
      }
    }
  }

  Future<RecordedClip?> stopRecording() {
    if (_stoppingFuture != null) return _stoppingFuture!;
    if (!_isRecording) return Future.value(null);

    _stoppingFuture = _performStopRecording().whenComplete(() {
      _stoppingFuture = null;
    });
    return _stoppingFuture!;
  }

  Future<RecordedClip?> _performStopRecording() async {
    _recordingGeneration++;
    _isRecording = false;
    _ticker?.cancel();
    _ticker = null;

    final sink = _sink;
    _sink = null;
    try {
      await sink?.flush();
      await sink?.close();
    } catch (_) {}

    final client = _client;
    _client = null;
    try {
      client?.close();
    } catch (_) {}

    final file = _activeFile;
    _activeFile = null;
    _recordingStation = null;
    _recordingStart = null;

    RecordedClip? savedClip;
    if (file != null && await file.exists()) {
      final stat = await file.stat();
      if (stat.size > 0) {
        savedClip = RecordedClip(
          file: file,
          displayName: file.uri.pathSegments.last,
          sizeBytes: stat.size,
          modifiedAt: stat.modified,
        );
      } else {
        try {
          await file.delete();
        } catch (_) {}
      }
    }

    await loadRecordings();
    notifyListeners();
    return savedClip;
  }

  Future<void> deleteRecording(RecordedClip clip) async {
    try {
      if (await clip.file.exists()) {
        await clip.file.delete();
      }
    } catch (_) {}
    await loadRecordings();
  }

  static String inferAudioExtension(String url, [String? contentType]) {
    final ct = (contentType ?? '').toLowerCase();
    if (ct.contains('audio/mpeg') || ct.contains('audio/mp3')) return 'mp3';
    if (ct.contains('audio/mp4') || ct.contains('audio/x-m4a')) return 'm4a';
    if (ct.contains('audio/aac')) return 'aac';
    if (ct.contains('audio/ogg')) return 'ogg';
    if (ct.contains('audio/wav') || ct.contains('audio/x-wav')) return 'wav';
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    for (final ext in const ['mp3', 'aac', 'm4a', 'ogg', 'wav']) {
      if (path.endsWith('.$ext')) return ext;
    }
    return 'mp3';
  }

  static String _mimeTypeForPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.aac')) return 'audio/aac';
    if (lower.endsWith('.m4a')) return 'audio/mp4';
    if (lower.endsWith('.ogg')) return 'audio/ogg';
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.ts')) return 'video/mp2t';
    return 'audio/mpeg';
  }

  Future<String?> exportClipToPhoneMusic(RecordedClip clip) async {
    try {
      final rawName = clip.file.uri.pathSegments.isNotEmpty
          ? clip.file.uri.pathSegments.last
          : 'Baruradio_audio.mp3';
      final saved = await _storageChannel.invokeMethod<String>('exportAudioToMusic', {
        'filePath': clip.file.path,
        'displayName': rawName,
        'mimeType': _mimeTypeForPath(rawName),
      });
      return saved;
    } catch (_) {
      return null;
    }
  }

  Future<RecordedClip?> downloadAudioFromUrl({
    required String url,
    String? title,
    bool saveToPhoneMusic = true,
  }) async {
    if (_isDownloadingAudio) return null;
    final cleanUrl = url.trim();
    final parsed = Uri.tryParse(cleanUrl);
    if (parsed == null || (parsed.scheme != 'http' && parsed.scheme != 'https')) {
      _downloadError = 'Enter a valid http:// or https:// audio link.';
      notifyListeners();
      return null;
    }

    _isDownloadingAudio = true;
    _downloadProgress = 0.0;
    _downloadStatus = 'Connecting...';
    _downloadError = null;
    notifyListeners();

    final client = http.Client();
    IOSink? sink;
    File? partFile;

    try {
      final request = http.Request('GET', parsed);
      request.headers['User-Agent'] = 'Baruradio/1.2';
      final response = await client.send(request).timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final ct = (response.headers['content-type'] ?? '').toLowerCase();
      if (ct.contains('text/html') || ct.contains('application/json')) {
        throw Exception('Link is a webpage, not a direct audio file');
      }

      final ext = inferAudioExtension(cleanUrl, ct);
      final rawTitle = (title != null && title.trim().isNotEmpty)
          ? title.trim()
          : (parsed.pathSegments.isNotEmpty ? parsed.pathSegments.last : 'Baruradio_Audio');
      final safeBase = rawTitle
          .replaceAll(RegExp(r'\.(mp3|aac|m4a|ogg|wav)$', caseSensitive: false), '')
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');

      final dir = await _getRecordingsDir();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${safeBase.isEmpty ? 'Audio' : safeBase}_$stamp.$ext';
      final finalPath = '${dir.path}/$fileName';
      partFile = File('$finalPath.part');
      final finalFile = File(finalPath);

      final total = response.contentLength ?? 0;
      int received = 0;
      sink = partFile.openWrite();

      await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          _downloadProgress = (received / total).clamp(0.0, 1.0);
        }
        final mb = (received / (1024 * 1024)).toStringAsFixed(2);
        _downloadStatus = total > 0
            ? 'Downloading $mb / ${(total / (1024 * 1024)).toStringAsFixed(2)} MB'
            : 'Downloading $mb MB';
        notifyListeners();
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (received <= 0 || (total > 0 && received != total)) {
        throw Exception('Incomplete download ($received bytes)');
      }

      await partFile.rename(finalPath);
      final stat = await finalFile.stat();
      final clip = RecordedClip(
        file: finalFile,
        displayName: fileName.replaceAll(RegExp(r'\.(mp3|aac|m4a|ogg|wav)$', caseSensitive: false), '').replaceAll('_', ' '),
        sizeBytes: stat.size,
        modifiedAt: stat.modified,
      );

      if (saveToPhoneMusic) {
        await exportClipToPhoneMusic(clip);
      }
      await loadRecordings();
      _downloadStatus = saveToPhoneMusic ? 'Saved to Music/Baruradio' : 'Saved offline';
      _isDownloadingAudio = false;
      notifyListeners();
      return clip;
    } catch (e) {
      await sink?.close();
      try {
        if (partFile != null && await partFile.exists()) {
          await partFile.delete();
        }
      } catch (_) {}
      _downloadError = '$e';
      _downloadStatus = '';
      _isDownloadingAudio = false;
      notifyListeners();
      return null;
    } finally {
      client.close();
    }
  }
}
