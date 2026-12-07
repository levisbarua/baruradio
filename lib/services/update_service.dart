import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/station.dart';
import 'station_service.dart';

class AppVersionInfo {
  final String versionName;
  final int versionCode;

  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
  });

  String get displayLabel =>
      versionCode > 0 ? 'v$versionName (build $versionCode)' : 'v$versionName';

  /// Compares two version strings like `v1.2.0` vs `1.1.5+2`.
  /// Returns > 0 if [a] > [b], 0 if equal, < 0 if [a] < [b].
  static int compareSemver(String a, String b) {
    final partsA = _parseVersionParts(a);
    final partsB = _parseVersionParts(b);
    final maxLen = partsA.length > partsB.length ? partsA.length : partsB.length;
    for (int i = 0; i < maxLen; i++) {
      final va = i < partsA.length ? partsA[i] : 0;
      final vb = i < partsB.length ? partsB[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  static List<int> _parseVersionParts(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx >= 0) {
      cleaned = cleaned.substring(0, plusIdx);
    }
    final dashIdx = cleaned.indexOf('-');
    if (dashIdx >= 0) {
      cleaned = cleaned.substring(0, dashIdx);
    }
    return cleaned
        .split('.')
        .map((segment) => int.tryParse(segment.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  bool isNewerThan(AppVersionInfo installed) {
    final cmp = compareSemver(versionName, installed.versionName);
    if (cmp != 0) return cmp > 0;
    if (versionCode > 0 && installed.versionCode > 0) {
      return versionCode > installed.versionCode;
    }
    return false;
  }
}

class RemoteReleaseInfo {
  final AppVersionInfo version;
  final String apkUrl;
  final String releaseNotes;
  final String publishedAt;
  final String htmlUrl;

  const RemoteReleaseInfo({
    required this.version,
    required this.apkUrl,
    this.releaseNotes = '',
    this.publishedAt = '',
    this.htmlUrl = '',
  });
}

class StationSyncResult {
  final bool success;
  final int addedCount;
  final int updatedCount;
  final int totalCount;
  final int catalogVersion;
  final String message;

  const StationSyncResult({
    required this.success,
    this.addedCount = 0,
    this.updatedCount = 0,
    this.totalCount = 0,
    this.catalogVersion = 0,
    required this.message,
  });
}

enum ApkUpdatePhase {
  idle,
  checking,
  downloading,
  needsPermission,
  readyToInstall,
  error,
}

class UpdateService extends ChangeNotifier {
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  static const MethodChannel _channel = MethodChannel('com.pulseradio.radio_app/updater');
  static const String defaultGithubRepo = 'levisbarua/baruradio';
  static const String _repoPrefKey = 'baruradio_github_repo';
  static const String _lastAutoCheckKey = 'baruradio_last_auto_update_check';

  String _githubRepo = defaultGithubRepo;
  AppVersionInfo _installedVersion = const AppVersionInfo(versionName: '1.1.0', versionCode: 2);
  RemoteCatalogMeta? _catalogMeta;
  RemoteReleaseInfo? _availableUpdate;

  bool _isSyncingStations = false;
  String _stationStatus = 'Not synced online yet';
  ApkUpdatePhase _apkPhase = ApkUpdatePhase.idle;
  String _apkStatus = 'Tap Check for Updates to check GitHub';
  double _downloadProgress = 0.0;
  int _downloadedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedApkPath;

  String get githubRepo => _githubRepo;
  AppVersionInfo get installedVersion => _installedVersion;
  RemoteCatalogMeta? get catalogMeta => _catalogMeta;
  RemoteReleaseInfo? get availableUpdate => _availableUpdate;
  bool get hasAppUpdate => _availableUpdate != null;

  bool get isSyncingStations => _isSyncingStations;
  String get stationStatus => _stationStatus;
  ApkUpdatePhase get apkPhase => _apkPhase;
  String get apkStatus => _apkStatus;
  double get downloadProgress => _downloadProgress;
  int get downloadedBytes => _downloadedBytes;
  int get totalBytes => _totalBytes;
  String? get downloadedApkPath => _downloadedApkPath;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRepo = prefs.getString(_repoPrefKey);
      if (savedRepo != null && isValidRepoSlug(savedRepo)) {
        _githubRepo = savedRepo;
      }
      _catalogMeta = await StationService.loadRemoteCatalogMeta();
      if (_catalogMeta != null) {
        _stationStatus = 'Synced catalog v${_catalogMeta!.catalogVersion}';
      }
      await _loadInstalledVersion();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _loadInstalledVersion() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
      if (raw != null) {
        _installedVersion = AppVersionInfo(
          versionName: raw['versionName'] as String? ?? '1.1.0',
          versionCode: (raw['versionCode'] as num?)?.toInt() ?? 2,
        );
      }
    } catch (_) {
      // Non-Android / widget tests keep fallback version.
    }
  }

  static bool isValidRepoSlug(String value) {
    return RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$').hasMatch(value.trim());
  }

  static String normalizeRepoSlug(String input) {
    var trimmed = input.trim();
    trimmed = trimmed.replaceFirst(RegExp(r'^https?://github\.com/'), '');
    trimmed = trimmed.replaceAll(RegExp(r'^/+|/+$'), '');
    if (trimmed.endsWith('.git')) {
      trimmed = trimmed.substring(0, trimmed.length - 4);
    }
    return trimmed;
  }

  Future<bool> setGithubRepo(String rawInput) async {
    final normalized = normalizeRepoSlug(rawInput);
    if (!isValidRepoSlug(normalized)) return false;
    _githubRepo = normalized;
    _availableUpdate = null;
    _apkPhase = ApkUpdatePhase.idle;
    _apkStatus = 'Source updated to $_githubRepo';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_repoPrefKey, normalized);
    notifyListeners();
    return true;
  }

  String get stationsFeedUrl =>
      'https://raw.githubusercontent.com/$_githubRepo/main/updates/stations.json';

  String get versionFeedUrl =>
      'https://raw.githubusercontent.com/$_githubRepo/main/updates/version.json';

  String get releasesApiUrl =>
      'https://api.github.com/repos/$_githubRepo/releases/latest';

  /// Runs a silent background sync on app start (throttled to every 6 hours).
  Future<StationSyncResult?> autoSyncIfDue({
    required List<RadioStation> currentStations,
    void Function(List<RadioStation> updatedStations, StationSyncResult result)? onStationsUpdated,
  }) async {
    await init();
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastEpoch = prefs.getInt(_lastAutoCheckKey) ?? 0;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (nowMs - lastEpoch < const Duration(hours: 6).inMilliseconds) {
        return null;
      }
      await prefs.setInt(_lastAutoCheckKey, nowMs);

      final syncResult = await syncStations(
        currentStations: currentStations,
        onStationsUpdated: onStationsUpdated,
      );
      await checkForAppUpdate();
      return syncResult;
    } catch (_) {
      return null;
    }
  }

  Future<StationSyncResult> syncStations({
    required List<RadioStation> currentStations,
    void Function(List<RadioStation> updatedStations, StationSyncResult result)? onStationsUpdated,
  }) async {
    if (_isSyncingStations) {
      return const StationSyncResult(success: false, message: 'Sync already in progress');
    }
    _isSyncingStations = true;
    _stationStatus = 'Checking $_githubRepo...';
    notifyListeners();

    try {
      final uri = Uri.parse(stationsFeedUrl).replace(
        queryParameters: {'t': DateTime.now().millisecondsSinceEpoch.toString()},
      );
      final response = await http.get(
        uri,
        headers: {'Cache-Control': 'no-cache'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 404) {
        _stationStatus = 'Online feed not published yet on $_githubRepo';
        _isSyncingStations = false;
        notifyListeners();
        return StationSyncResult(success: false, message: _stationStatus);
      }
      if (response.statusCode != 200) {
        _stationStatus = 'Sync failed (HTTP ${response.statusCode})';
        _isSyncingStations = false;
        notifyListeners();
        return StationSyncResult(success: false, message: _stationStatus);
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawList = (decoded['stations'] as List? ?? const []);
      final remoteStations = rawList
          .map((e) => RadioStation.fromJson(e as Map<String, dynamic>))
          .where((s) => s.id.trim().isNotEmpty && s.streamUrl.trim().isNotEmpty)
          .toList();

      if (remoteStations.isEmpty) {
        _stationStatus = 'Remote catalog was empty';
        _isSyncingStations = false;
        notifyListeners();
        return StationSyncResult(success: false, message: _stationStatus);
      }

      final deletedIds = (decoded['deletedIds'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();
      final catalogVersion = (decoded['catalogVersion'] as num?)?.toInt() ?? 1;
      final updatedAt = decoded['updatedAt'] as String? ?? '';

      final prevById = {for (final s in currentStations) s.id: s};
      final merged = await StationService.saveRemoteCatalog(
        stations: remoteStations,
        deletedIds: deletedIds,
        catalogVersion: catalogVersion,
        updatedAt: updatedAt,
      );
      _catalogMeta = await StationService.loadRemoteCatalogMeta();

      int added = 0;
      int updated = 0;
      for (final s in merged) {
        final old = prevById[s.id];
        if (old == null) {
          added++;
        } else if (old.streamUrl != s.streamUrl ||
            old.name != s.name ||
            old.genre != s.genre ||
            old.bitrate != s.bitrate ||
            old.favicon != s.favicon) {
          updated++;
        }
      }

      final summaryMsg = (added == 0 && updated == 0)
          ? 'Stations up to date (${merged.length} stations)'
          : 'Synced: $added new, $updated updated (${merged.length} total)';

      final res = StationSyncResult(
        success: true,
        addedCount: added,
        updatedCount: updated,
        totalCount: merged.length,
        catalogVersion: catalogVersion,
        message: summaryMsg,
      );
      _stationStatus = summaryMsg;
      _isSyncingStations = false;
      notifyListeners();
      onStationsUpdated?.call(merged, res);
      return res;
    } catch (e) {
      _stationStatus = 'Sync offline or unreachable';
      _isSyncingStations = false;
      notifyListeners();
      return StationSyncResult(success: false, message: _stationStatus);
    }
  }

  Future<RemoteReleaseInfo?> checkForAppUpdate() async {
    if (_apkPhase == ApkUpdatePhase.downloading || _apkPhase == ApkUpdatePhase.checking) {
      return _availableUpdate;
    }
    _apkPhase = ApkUpdatePhase.checking;
    _apkStatus = 'Checking GitHub for new Baruradio builds...';
    notifyListeners();

    await _loadInstalledVersion();

    RemoteReleaseInfo? bestCandidate;
    bool hitNotFound = false;

    // 1) Check raw updates/version.json (no GitHub API IP rate limits)
    try {
      final manifestUri = Uri.parse(versionFeedUrl).replace(
        queryParameters: {'t': DateTime.now().millisecondsSinceEpoch.toString()},
      );
      final res = await http.get(
        manifestUri,
        headers: {'Cache-Control': 'no-cache'},
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final candidate = parseVersionManifest(data);
        if (candidate != null) {
          bestCandidate = candidate;
        }
      } else if (res.statusCode == 404) {
        hitNotFound = true;
      }
    } catch (_) {}

    // 2) Also check GitHub Releases API latest release
    try {
      final relRes = await http.get(
        Uri.parse(releasesApiUrl),
        headers: {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Baruradio-Updater',
        },
      ).timeout(const Duration(seconds: 8));

      if (relRes.statusCode == 200) {
        final data = jsonDecode(relRes.body) as Map<String, dynamic>;
        final releaseCandidate = parseGithubRelease(data);
        if (releaseCandidate != null) {
          if (bestCandidate == null ||
              releaseCandidate.version.isNewerThan(bestCandidate.version)) {
            bestCandidate = releaseCandidate;
          }
        }
        hitNotFound = false;
      } else if (relRes.statusCode == 404 && bestCandidate == null) {
        hitNotFound = true;
      }
    } catch (_) {}

    if (bestCandidate != null && bestCandidate.version.isNewerThan(_installedVersion)) {
      _availableUpdate = bestCandidate;
      _apkPhase = ApkUpdatePhase.idle;
      _apkStatus = 'Update ${bestCandidate.version.displayLabel} available!';
      notifyListeners();
      return bestCandidate;
    }

    _availableUpdate = null;
    _apkPhase = ApkUpdatePhase.idle;
    if (bestCandidate != null) {
      _apkStatus = 'Baruradio ${_installedVersion.displayLabel} is up to date';
    } else if (hitNotFound) {
      _apkStatus = 'No online release feed found yet at $_githubRepo';
    } else {
      _apkStatus = 'Could not reach GitHub updates';
    }
    notifyListeners();
    return null;
  }

  static RemoteReleaseInfo? parseVersionManifest(Map<String, dynamic> data) {
    final versionName = (data['versionName'] as String? ?? '').trim();
    final apkUrl = (data['apkUrl'] as String? ?? '').trim();
    if (versionName.isEmpty || apkUrl.isEmpty) return null;
    final versionCode = (data['versionCode'] as num?)?.toInt() ?? 0;
    return RemoteReleaseInfo(
      version: AppVersionInfo(versionName: versionName, versionCode: versionCode),
      apkUrl: apkUrl,
      releaseNotes: (data['releaseNotes'] as String? ?? '').trim(),
      publishedAt: (data['publishedAt'] as String? ?? '').trim(),
    );
  }

  static RemoteReleaseInfo? parseGithubRelease(Map<String, dynamic> data) {
    final tag = (data['tag_name'] as String? ?? '').trim();
    if (tag.isEmpty) return null;

    final assets = (data['assets'] as List? ?? const []);
    String apkUrl = '';
    for (final rawAsset in assets) {
      final asset = rawAsset as Map<String, dynamic>;
      final name = (asset['name'] as String? ?? '').toLowerCase();
      final url = (asset['browser_download_url'] as String? ?? '').trim();
      if (name.endsWith('.apk') && url.isNotEmpty) {
        apkUrl = url;
        break;
      }
    }
    if (apkUrl.isEmpty) return null;

    var versionName = tag;
    if (versionName.startsWith('v') || versionName.startsWith('V')) {
      versionName = versionName.substring(1);
    }
    int versionCode = 0;
    final plusIdx = versionName.indexOf('+');
    if (plusIdx >= 0) {
      versionCode = int.tryParse(versionName.substring(plusIdx + 1)) ?? 0;
      versionName = versionName.substring(0, plusIdx);
    }

    return RemoteReleaseInfo(
      version: AppVersionInfo(versionName: versionName, versionCode: versionCode),
      apkUrl: apkUrl,
      releaseNotes: (data['body'] as String? ?? '').trim(),
      publishedAt: (data['published_at'] as String? ?? '').trim(),
      htmlUrl: (data['html_url'] as String? ?? '').trim(),
    );
  }

  Future<bool> canInstallApkPackages() async {
    try {
      final allowed = await _channel.invokeMethod<bool>('canRequestPackageInstalls');
      return allowed ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    try {
      await _channel.invokeMethod('openInstallUnknownAppsSettings');
    } catch (_) {}
  }

  Future<void> refreshInstallPermissionState() async {
    if (_apkPhase != ApkUpdatePhase.needsPermission) return;
    final allowed = await canInstallApkPackages();
    if (allowed) {
      _apkPhase = ApkUpdatePhase.idle;
      _apkStatus = _availableUpdate != null
          ? 'Permission granted — tap Install Now for ${_availableUpdate!.version.displayLabel}'
          : 'Install permission granted';
      notifyListeners();
    }
  }

  Future<void> downloadAndInstallUpdate() async {
    if (_apkPhase == ApkUpdatePhase.downloading || _apkPhase == ApkUpdatePhase.checking) {
      return;
    }
    final release = _availableUpdate;
    if (release == null) return;

    final canInstall = await canInstallApkPackages();
    if (!canInstall) {
      _apkPhase = ApkUpdatePhase.needsPermission;
      _apkStatus = 'Allow "Install unknown apps" for Baruradio, then tap Install again.';
      notifyListeners();
      return;
    }

    _apkPhase = ApkUpdatePhase.downloading;
    _downloadProgress = 0.0;
    _downloadedBytes = 0;
    _totalBytes = 0;
    _apkStatus = 'Starting download...';
    notifyListeners();

    final client = http.Client();
    IOSink? sink;
    File? partFile;

    try {
      final dirPath = await _channel.invokeMethod<String>('getUpdatesDir');
      if (dirPath == null || dirPath.isEmpty) {
        throw Exception('Could not access updates cache directory');
      }
      final safeVer = release.version.versionName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final finalPath = '$dirPath${Platform.pathSeparator}Baruradio-v$safeVer.apk';
      partFile = File('$finalPath.part');
      final finalFile = File(finalPath);

      try {
        final cacheDir = Directory(dirPath);
        if (await cacheDir.exists()) {
          await for (final entity in cacheDir.list()) {
            if (entity is File && entity.path != finalPath) {
              await entity.delete();
            }
          }
        }
      } catch (_) {}

      final request = http.Request('GET', Uri.parse(release.apkUrl));
      request.headers['User-Agent'] = 'Baruradio-Updater';
      final response = await client.send(request).timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Download failed (HTTP ${response.statusCode})');
      }

      _totalBytes = response.contentLength ?? 0;
      sink = partFile.openWrite();
      List<int>? headerBytes;

      await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
        if (headerBytes == null && chunk.isNotEmpty) {
          headerBytes = chunk.take(4).toList();
        }
        sink.add(chunk);
        _downloadedBytes += chunk.length;
        if (_totalBytes > 0) {
          _downloadProgress = (_downloadedBytes / _totalBytes).clamp(0.0, 1.0);
        }
        final mbDone = (_downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
        final mbTotal = _totalBytes > 0 ? (_totalBytes / (1024 * 1024)).toStringAsFixed(1) : '?';
        _apkStatus = 'Downloading $mbDone / $mbTotal MB';
        notifyListeners();
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (_totalBytes > 0 && _downloadedBytes != _totalBytes) {
        throw Exception('Incomplete download ($_downloadedBytes / $_totalBytes bytes)');
      }

      // Verify ZIP/APK magic bytes ("PK") so an error HTML page never reaches installer.
      if (headerBytes == null ||
          headerBytes.length < 2 ||
          headerBytes[0] != 0x50 ||
          headerBytes[1] != 0x4B ||
          _downloadedBytes < 1024 * 1024) {
        throw Exception('Downloaded file is not a valid APK package');
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalPath);

      _downloadedApkPath = finalPath;
      _apkPhase = ApkUpdatePhase.readyToInstall;
      _apkStatus = 'Launching Android installer...';
      notifyListeners();

      await _channel.invokeMethod('installApk', {'filePath': finalPath});
    } catch (e) {
      await sink?.close();
      try {
        if (partFile != null && await partFile.exists()) {
          await partFile.delete();
        }
      } catch (_) {}
      _apkPhase = ApkUpdatePhase.error;
      _apkStatus = 'Update failed: $e';
      notifyListeners();
    } finally {
      client.close();
    }
  }
}
