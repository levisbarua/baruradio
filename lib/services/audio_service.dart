import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:audio_session/audio_session.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/station.dart';
import 'played_tracks_service.dart';
import 'station_service.dart';

class RadioAudioManager extends ChangeNotifier {
  static final RadioAudioManager _instance = RadioAudioManager._internal();
  factory RadioAudioManager() => _instance;

  static const String _eqPresetKey = 'pulse_eq_preset';
  static const String _loudnessKey = 'pulse_loudness_boost';

  static const Map<String, List<double>> equalizerPresets = {
    'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass Boost': [5.5, 3.5, 0.0, 0.5, 1.0],
    'Voice / Talk': [-2.0, 0.5, 4.0, 3.5, -1.0],
    'Pop / Club': [2.5, 1.0, -0.5, 2.5, 3.5],
    'Jazz': [3.0, 1.5, -1.0, 2.0, 3.0],
    'Night': [2.0, 0.0, -1.5, -1.0, -2.5],
  };

  final AndroidEqualizer _equalizer = AndroidEqualizer();
  final AndroidLoudnessEnhancer _loudnessEnhancer = AndroidLoudnessEnhancer();
  late final AudioPlayer _player;

  RadioStation? _currentStation;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _shouldBePlaying = false;
  bool _pausedByInterruption = false;
  bool _isPlayingLocalFile = false;
  String? _errorMessage;
  String? _nowPlayingTitle;
  double _volume = 0.8;

  // Equalizer State
  String _selectedPreset = 'Flat';
  bool _loudnessBoost = false;
  List<AndroidEqualizerBand> _bands = [];
  double _minDb = -15.0;
  double _maxDb = 15.0;

  // Recent History Callback
  void Function(List<RadioStation> recent)? onHistoryUpdated;

  // Auto-reconnect & Watchdog
  static const MethodChannel _networkChannel = MethodChannel('com.pulseradio.radio_app/network');
  Timer? _reconnectTimer;
  Timer? _watchdogTimer;
  int _reconnectAttempts = 0;
  int _streamGeneration = 0;
  bool _waitingForNetwork = false;
  DateTime? _bufferingSince;
  DateTime? _lastStreamStartAt;
  DateTime? _lastNetworkResumeAt;
  DateTime? _lastWaitingProbeAt;
  static const int _maxReconnectAttempts = 8;

  // Sleep Timer
  Timer? _sleepTimer;
  Timer? _countdownTicker;
  DateTime? _sleepEndTime;
  int _sleepFadeGeneration = 0;
  bool _isFadingOut = false;

  // Stream Subscriptions
  StreamSubscription<void>? _noisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<IcyMetadata?>? _icySub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<PlaybackEvent>? _playbackEventSub;

  RadioStation? get currentStation => _currentStation;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  bool get isPlayingLocalFile => _isPlayingLocalFile;
  bool get waitingForNetwork => _waitingForNetwork;
  String? get errorMessage => _errorMessage;
  String? get nowPlayingTitle => _nowPlayingTitle;
  double get volume => _volume;
  DateTime? get sleepEndTime => _sleepEndTime;
  String get selectedPreset => _selectedPreset;
  bool get loudnessBoost => _loudnessBoost;
  List<AndroidEqualizerBand> get eqBands => _bands;
  double get minEqDb => _minDb;
  double get maxEqDb => _maxDb;

  Duration? get remainingSleepTime =>
      _sleepEndTime?.difference(DateTime.now());

  RadioAudioManager._internal() {
    _player = AudioPlayer(
      audioPipeline: AudioPipeline(
        androidAudioEffects: [_equalizer, _loudnessEnhancer],
      ),
    );
    _initAudio();
  }

  Future<void> _initAudio() async {
    _networkChannel.setMethodCallHandler(_handleNetworkCall);
    PlayedTracksService().init();
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());

      _noisySub = session.becomingNoisyEventStream.listen((_) {
        if (_isPlaying) {
          _shouldBePlaying = false;
          _cancelReconnect();
          _player.pause();
        }
      });

      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              _player.setVolume((_volume * 0.3).clamp(0.0, 1.0));
              break;
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              if (_isPlaying) {
                _pausedByInterruption = true;
                _player.pause();
              }
              break;
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              _player.setVolume(_volume);
              break;
            case AudioInterruptionType.pause:
              if (_pausedByInterruption && _shouldBePlaying) {
                _pausedByInterruption = false;
                _player.play();
              }
              break;
            case AudioInterruptionType.unknown:
              _pausedByInterruption = false;
              break;
          }
        }
      });

      _icySub = _player.icyMetadataStream.listen((metadata) {
        final rawTitle = metadata?.info?.title?.trim();
        if (rawTitle != null && rawTitle.isNotEmpty && !_isPlayingLocalFile) {
          final station = _currentStation;
          if (station != null) {
            PlayedTracksService().recordTrack(title: rawTitle, station: station);
          }
          if (_nowPlayingTitle != rawTitle) {
            _nowPlayingTitle = rawTitle;
            notifyListeners();
          }
        }
      });

      _playerStateSub = _player.playerStateStream.listen((state) {
        _isPlaying = state.playing;
        _isBuffering = state.processingState == ProcessingState.buffering ||
            state.processingState == ProcessingState.loading;

        if (_isBuffering) {
          _bufferingSince ??= DateTime.now();
        } else {
          _bufferingSince = null;
        }

        if (state.playing && state.processingState == ProcessingState.ready) {
          _reconnectAttempts = 0;
          _waitingForNetwork = false;
          _bufferingSince = null;
          _errorMessage = null;
          _cancelReconnect();
          _ensureEqLoaded();
        } else if (_shouldBePlaying &&
            !_isPlayingLocalFile &&
            !_pausedByInterruption &&
            state.processingState == ProcessingState.completed) {
          _scheduleReconnect('Stream dropped. Reconnecting...');
        } else if (_isPlayingLocalFile &&
            state.processingState == ProcessingState.completed) {
          _shouldBePlaying = false;
          _isPlaying = false;
          _player.pause();
        }

        notifyListeners();
      });

      _playbackEventSub = _player.playbackEventStream.listen(
        (event) {},
        onError: (Object e, StackTrace stackTrace) {
          if (_shouldBePlaying && !_isPlayingLocalFile && !_pausedByInterruption) {
            _scheduleReconnect('Connection interrupted. Reconnecting...');
          } else {
            _errorMessage = 'Stream connection error. Try another station.';
            _isBuffering = false;
            _isPlaying = false;
            notifyListeners();
          }
        },
      );

      _watchdogTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        if (!_shouldBePlaying ||
            _isPlayingLocalFile ||
            _pausedByInterruption ||
            _currentStation == null ||
            _reconnectTimer != null) {
          return;
        }
        if (_waitingForNetwork) {
          final now = DateTime.now();
          if (_lastWaitingProbeAt == null ||
              now.difference(_lastWaitingProbeAt!) >= const Duration(seconds: 30)) {
            _lastWaitingProbeAt = now;
            _probeAndResumeIfOnline();
          }
          return;
        }
        if (_isBuffering &&
            _bufferingSince != null &&
            DateTime.now().difference(_bufferingSince!) >= const Duration(seconds: 15)) {
          _scheduleReconnect('Stream hung. Reconnecting...');
          return;
        }
        if (!_isPlaying && !_isBuffering) {
          _scheduleReconnect('Refreshing stream...');
        }
      });

      await _loadEqualizerPrefs();
      await _player.setVolume(_volume);
    } catch (e) {
      if (kDebugMode) {
        print('Error configuring audio session: $e');
      }
    }
  }

  Future<void> _loadEqualizerPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _selectedPreset = prefs.getString(_eqPresetKey) ?? 'Flat';
      _loudnessBoost = prefs.getBool(_loudnessKey) ?? false;
      await _loudnessEnhancer.setEnabled(_loudnessBoost);
      await _loudnessEnhancer.setTargetGain(_loudnessBoost ? 4.5 : 0.0);
    } catch (_) {}
  }

  bool _eqInitialized = false;
  Future<void> _ensureEqLoaded() async {
    if (_eqInitialized) return;
    try {
      await _equalizer.setEnabled(true);
      final params = await _equalizer.parameters;
      _bands = params.bands;
      _minDb = params.minDecibels;
      _maxDb = params.maxDecibels;
      _eqInitialized = true;
      await applyEqualizerPreset(_selectedPreset, save: false);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> applyEqualizerPreset(String presetName, {bool save = true}) async {
    _selectedPreset = presetName;
    final gains = equalizerPresets[presetName];
    if (gains != null && _bands.isNotEmpty) {
      await _equalizer.setEnabled(presetName != 'Flat');
      for (int i = 0; i < _bands.length; i++) {
        final target = i < gains.length ? gains[i] : 0.0;
        await _bands[i].setGain(target.clamp(_minDb, _maxDb));
      }
    }
    if (save) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_eqPresetKey, presetName);
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> setBandGain(int index, double gainDb) async {
    if (index < 0 || index >= _bands.length) return;
    _selectedPreset = 'Custom';
    await _equalizer.setEnabled(true);
    await _bands[index].setGain(gainDb.clamp(_minDb, _maxDb));
    notifyListeners();
  }

  Future<void> setLoudnessBoost(bool enabled) async {
    _loudnessBoost = enabled;
    try {
      await _loudnessEnhancer.setEnabled(enabled);
      await _loudnessEnhancer.setTargetGain(enabled ? 4.5 : 0.0);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_loudnessKey, enabled);
    } catch (_) {}
    notifyListeners();
  }

  Future<dynamic> _handleNetworkCall(MethodCall call) async {
    if (call.method == 'onNetworkRestored') {
      await _onNetworkRestored();
    }
  }

  Future<void> _probeAndResumeIfOnline() async {
    try {
      final online = await _networkChannel.invokeMethod<bool>('isNetworkConnected');
      if (online == true) {
        await _onNetworkRestored();
      }
    } catch (_) {}
  }

  Future<void> _onNetworkRestored() async {
    if (!_shouldBePlaying || _isPlayingLocalFile || _pausedByInterruption) return;
    final station = _currentStation;
    if (station == null) return;
    if (_isPlaying && !_isBuffering && !_waitingForNetwork) return;

    final now = DateTime.now();
    // Do not interrupt a fresh handshake that started in the last few seconds.
    if (!_waitingForNetwork &&
        _lastStreamStartAt != null &&
        now.difference(_lastStreamStartAt!) < const Duration(seconds: 5)) {
      return;
    }
    if (_lastNetworkResumeAt != null &&
        now.difference(_lastNetworkResumeAt!) < const Duration(seconds: 3)) {
      return;
    }
    _lastNetworkResumeAt = now;

    _cancelReconnect();
    _reconnectAttempts = 0;
    _waitingForNetwork = false;
    _errorMessage = 'Network restored. Resuming ${station.name}...';
    _isBuffering = true;
    _bufferingSince = now;
    notifyListeners();
    await _startStream(station);
  }

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _scheduleReconnect(String statusMsg) {
    if (!_shouldBePlaying || _currentStation == null || _isPlayingLocalFile) return;
    if (_reconnectTimer != null) return;

    if (_reconnectAttempts >= _maxReconnectAttempts) {
      // Keep _shouldBePlaying = true so Android NetworkCallback resumes playback automatically when online.
      _waitingForNetwork = true;
      _isBuffering = false;
      _isPlaying = false;
      _bufferingSince = null;
      _lastWaitingProbeAt = DateTime.now();
      _errorMessage = 'Waiting for network to resume ${_currentStation!.name}...';
      notifyListeners();
      return;
    }

    _reconnectAttempts++;
    final delaySec = (_reconnectAttempts * 2).clamp(2, 10);
    _waitingForNetwork = false;
    _errorMessage = statusMsg;
    _isBuffering = true;
    _bufferingSince = DateTime.now();
    notifyListeners();

    _reconnectTimer = Timer(Duration(seconds: delaySec), () async {
      _reconnectTimer = null;
      if (!_shouldBePlaying || _currentStation == null) return;
      await _startStream(_currentStation!);
    });
  }

  Future<void> _startStream(RadioStation station) async {
    final gen = ++_streamGeneration;
    _lastStreamStartAt = DateTime.now();
    _bufferingSince = _lastStreamStartAt;
    try {
      await _player.stop();
      if (gen != _streamGeneration) return;

      final mediaItem = MediaItem(
        id: station.id,
        album: '${station.genre} • ${station.country}',
        title: station.name,
        artist: station.country,
        artUri: station.favicon.isNotEmpty ? Uri.tryParse(station.favicon) : null,
      );

      await _player
          .setAudioSource(
            AudioSource.uri(
              Uri.parse(station.streamUrl),
              tag: mediaItem,
            ),
          )
          .timeout(const Duration(seconds: 12));
      if (gen != _streamGeneration) return;
      await _player.play();
    } catch (e) {
      if (gen != _streamGeneration) return;
      if (_shouldBePlaying && !_pausedByInterruption) {
        _scheduleReconnect('Waiting for network / reconnecting...');
      } else {
        _errorMessage = 'Unable to play stream ($e)';
        _isBuffering = false;
        _isPlaying = false;
        _bufferingSince = null;
        notifyListeners();
      }
    }
  }

  Future<void> playStation(RadioStation station, {bool autoPlay = true}) async {
    if (station.streamUrl.isEmpty) {
      _errorMessage = 'Station does not have a valid stream URL.';
      notifyListeners();
      return;
    }

    _cancelReconnect();
    _abortSleepFadeIfActive();
    _reconnectAttempts = 0;
    _waitingForNetwork = false;
    _pausedByInterruption = false;
    _isPlayingLocalFile = false;
    _shouldBePlaying = autoPlay;
    _currentStation = station;
    _nowPlayingTitle = null;
    _errorMessage = null;
    _isBuffering = autoPlay;
    _bufferingSince = autoPlay ? DateTime.now() : null;
    notifyListeners();

    if (autoPlay) {
      final updatedRecent = await StationService.addRecentStation(station);
      if (updatedRecent.isNotEmpty) {
        onHistoryUpdated?.call(updatedRecent);
      }
      await _startStream(station);
    }
  }

  Future<void> playLocalRecording(String filePath, String title) async {
    _cancelReconnect();
    _abortSleepFadeIfActive();
    _reconnectAttempts = 0;
    _pausedByInterruption = false;
    _isPlayingLocalFile = true;
    _shouldBePlaying = true;
    _errorMessage = null;
    _nowPlayingTitle = 'Recorded Clip';

    _currentStation = RadioStation(
      id: 'rec-${filePath.hashCode}',
      name: title,
      genre: 'Saved Recording',
      country: 'Offline',
      bitrate: 'Local File',
      streamUrl: filePath,
      description: 'Playing recorded broadcast from phone storage',
    );
    _isBuffering = true;
    notifyListeners();

    try {
      await _player.stop();
      await _player.setAudioSource(
        AudioSource.file(
          filePath,
          tag: MediaItem(
            id: 'rec-${filePath.hashCode}',
            album: 'Saved Radio Recording',
            title: title,
            artist: 'Baruradio',
          ),
        ),
      );
      await _player.play();
    } catch (e) {
      _shouldBePlaying = false;
      _isBuffering = false;
      _errorMessage = 'Cannot play recording ($e)';
      notifyListeners();
    }
  }

  Future<void> togglePlayPause() async {
    if (_currentStation == null) return;

    if (_isPlaying || _shouldBePlaying) {
      _shouldBePlaying = false;
      _waitingForNetwork = false;
      _bufferingSince = null;
      _errorMessage = null;
      _pausedByInterruption = false;
      _cancelReconnect();
      await _player.pause();
    } else {
      final needsRestart = _waitingForNetwork || _errorMessage != null;
      _abortSleepFadeIfActive();
      _shouldBePlaying = true;
      _waitingForNetwork = false;
      _pausedByInterruption = false;
      _reconnectAttempts = 0;
      _errorMessage = null;
      if (_isPlayingLocalFile) {
        await _player.play();
      } else if (needsRestart ||
          _player.processingState == ProcessingState.idle ||
          _player.processingState == ProcessingState.completed) {
        await _startStream(_currentStation!);
      } else {
        await _player.play();
      }
    }
  }

  Future<void> setVolume(double val) async {
    _volume = val.clamp(0.0, 1.0);
    await _player.setVolume(_volume);
    notifyListeners();
  }

  void _abortSleepFadeIfActive() {
    _sleepFadeGeneration++;
    if (_isFadingOut) {
      _isFadingOut = false;
      _player.setVolume(_volume);
    }
  }

  void setSleepTimer(int minutes) {
    if (minutes <= 0) {
      _sleepTimer?.cancel();
      _countdownTicker?.cancel();
      _abortSleepFadeIfActive();
      _sleepEndTime = null;
      notifyListeners();
      return;
    }
    _scheduleSleepDuration(Duration(minutes: minutes));
  }

  void extendSleepTimer(int extraMinutes) {
    if (extraMinutes <= 0) return;
    final remaining = remainingSleepTime;
    final base = (remaining != null && remaining.inSeconds > 0)
        ? remaining
        : Duration.zero;
    _scheduleSleepDuration(base + Duration(minutes: extraMinutes));
  }

  void _scheduleSleepDuration(Duration duration) {
    _sleepTimer?.cancel();
    _countdownTicker?.cancel();
    _abortSleepFadeIfActive();
    final fadeGen = _sleepFadeGeneration;

    _sleepEndTime = DateTime.now().add(duration);
    notifyListeners();

    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepEndTime == null || DateTime.now().isAfter(_sleepEndTime!)) {
        timer.cancel();
      } else {
        notifyListeners();
      }
    });

    _sleepTimer = Timer(duration, () async {
      _isFadingOut = true;
      _shouldBePlaying = false;
      _cancelReconnect();
      double v = _volume;
      for (int i = 0; i < 6; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (fadeGen != _sleepFadeGeneration) {
          _isFadingOut = false;
          return;
        }
        v = (v - 0.15).clamp(0.0, 1.0);
        await _player.setVolume(v);
      }
      if (fadeGen != _sleepFadeGeneration) {
        _isFadingOut = false;
        return;
      }
      _isFadingOut = false;
      await _player.pause();
      await _player.setVolume(_volume);
      _sleepEndTime = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _networkChannel.setMethodCallHandler(null);
    _cancelReconnect();
    _watchdogTimer?.cancel();
    _sleepTimer?.cancel();
    _countdownTicker?.cancel();
    _noisySub?.cancel();
    _interruptionSub?.cancel();
    _icySub?.cancel();
    _playerStateSub?.cancel();
    _playbackEventSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
