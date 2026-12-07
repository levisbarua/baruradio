import 'dart:async';
import 'package:flutter/material.dart';
import '../models/station.dart';
import '../services/alarm_service.dart';
import '../services/audio_service.dart';
import '../services/played_tracks_service.dart';
import '../services/recording_service.dart';
import '../services/station_service.dart';
import '../services/update_service.dart';
import '../widgets/alarm_modal.dart';
import '../widgets/download_audio_modal.dart';
import '../widgets/equalizer_modal.dart';
import '../widgets/mini_player.dart';
import '../widgets/played_tracks_modal.dart';
import '../widgets/recordings_modal.dart';
import '../widgets/sleep_timer_modal.dart';
import '../widgets/station_logo.dart';
import '../widgets/updates_modal.dart';
import '../widgets/visualizer_bars.dart';
import 'car_mode_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final RadioAudioManager _audio = RadioAudioManager();
  final RecordingService _recorder = RecordingService();
  final RadioAlarmService _alarm = RadioAlarmService();
  final UpdateService _updater = UpdateService();
  final PlayedTracksService _playedTracks = PlayedTracksService();
  final TextEditingController _searchController = TextEditingController();

  List<RadioStation> _curatedStations = [];
  List<RadioStation> _customStations = [];
  List<RadioStation> _favorites = [];
  List<RadioStation> _recentStations = [];
  List<RadioStation> _globalSearchResults = [];

  bool _isLoadingGlobal = false;
  String _selectedGenre = 'All';
  String _selectedWorldCountry = 'KE';
  String _searchQuery = '';
  Timer? _searchDebounce;
  int _searchRequestId = 0;

  final List<String> _genres = [
    'All',
    'Kenya',
    'News',
    'Swahili',
    'Pop',
    'Urban',
    'Gospel',
    'Vernacular',
    'Jazz',
    'Electronic',
    'Classical',
    'Ambient',
  ];

  final List<Map<String, String>> _worldCountries = [
    {'label': 'Kenya', 'code': 'KE'},
    {'label': 'Uganda', 'code': 'UG'},
    {'label': 'Tanzania', 'code': 'TZ'},
    {'label': 'Nigeria', 'code': 'NG'},
    {'label': 'South Africa', 'code': 'ZA'},
    {'label': 'UK', 'code': 'GB'},
    {'label': 'USA', 'code': 'US'},
    {'label': 'All World', 'code': ''},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      setState(() {});
      if (_tabController.index == 1 && _globalSearchResults.isEmpty && !_isLoadingGlobal) {
        _searchGlobal();
      }
    });

    _audio.onHistoryUpdated = (recent) {
      if (mounted) setState(() => _recentStations = recent);
    };
    _recorder.loadRecordings();
    _loadData();
  }

  Future<void> _loadData() async {
    _curatedStations = await StationService.loadEffectiveCuratedStations();
    _favorites = await StationService.loadFavorites();
    _customStations = await StationService.loadCustomStations();
    _recentStations = await StationService.loadRecentStations();
    final lastStation = await StationService.loadLastStation();
    await _updater.init();
    await _playedTracks.init();

    final launchedByAlarm = await _alarm.init(onTriggered: (station) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Wake-up alarm playing ${station.name}'),
          backgroundColor: const Color(0xFF2563EB),
        ),
      );
    });

    // Resume last played station or default to first curated station (unless alarm already started playback)
    if (!launchedByAlarm && _curatedStations.isNotEmpty && _audio.currentStation == null) {
      _audio.playStation(lastStation ?? _curatedStations.first);
    }
    if (mounted) setState(() {});

    // Non-blocking background sync for stations & GitHub Releases app updates
    _updater.autoSyncIfDue(
      currentStations: _curatedStations,
      onStationsUpdated: (updatedStations, result) {
        if (!mounted) return;
        setState(() => _curatedStations = updatedStations);
        if (result.addedCount > 0 || result.updatedCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.message),
              backgroundColor: const Color(0xFF2563EB),
            ),
          );
        }
      },
    );
  }

  void _openUpdatesModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => UpdatesModal(
        currentStations: _curatedStations,
        onStationsUpdated: (updatedStations, _) {
          if (mounted) {
            setState(() => _curatedStations = updatedStations);
          }
        },
      ),
    );
  }

  void _openPlayedTracksModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => PlayedTracksModal(
        availableStations: [..._favorites, ..._curatedStations, ..._customStations],
        onPlayStation: (station) => _audio.playStation(station),
      ),
    );
  }

  void _openDownloadAudioModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const DownloadAudioModal(),
    );
  }

  bool _isFavorite(String id) {
    return _favorites.any((s) => s.id == id);
  }

  void _toggleFavorite(RadioStation station) {
    setState(() {
      if (_isFavorite(station.id)) {
        _favorites.removeWhere((s) => s.id == station.id);
      } else {
        _favorites.insert(0, station);
      }
    });
    StationService.saveFavorites(_favorites);
  }

  Future<void> _searchGlobal() async {
    final reqId = ++_searchRequestId;
    setState(() => _isLoadingGlobal = true);
    final results = await StationService.searchGlobalStations(
      query: _searchQuery,
      countryCode: _selectedWorldCountry,
    );
    if (!mounted || reqId != _searchRequestId) return;
    setState(() {
      _globalSearchResults = results;
      _isLoadingGlobal = false;
    });
  }

  List<RadioStation> _getFilteredCurated() {
    final list = [..._curatedStations, ..._customStations];
    return list.where((s) {
      final matchGenre = _selectedGenre == 'All' ||
          (_selectedGenre == 'Kenya'
              ? s.country.toLowerCase() == 'kenya'
              : s.genre.toLowerCase().contains(_selectedGenre.toLowerCase()));
      final matchSearch = _searchQuery.isEmpty ||
          s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.genre.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.country.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchGenre && matchSearch;
    }).toList();
  }

  void _playRelativeStation(int delta) {
    final activeList = _tabController.index == 0
        ? _getFilteredCurated()
        : (_tabController.index == 1 ? _globalSearchResults : _getFilteredFavorites());
    final list = activeList.isNotEmpty ? activeList : _curatedStations;
    if (list.isEmpty) return;

    final curIdx = list.indexWhere((s) => s.id == _audio.currentStation?.id);
    final nextIdx = curIdx < 0 ? 0 : (curIdx + delta + list.length) % list.length;
    _audio.playStation(list[nextIdx]);
  }

  List<RadioStation> _getFilteredFavorites() {
    return _favorites.where((s) {
      return _searchQuery.isEmpty ||
          s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.genre.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.country.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  void _showAddCustomDialog() {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final genreCtrl = TextEditingController();
    final countryCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0D1117),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Add Custom Stream', style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Station Name *',
                  labelStyle: TextStyle(color: Color(0xFFCBD5E1)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Direct Stream URL (http/https) *',
                  labelStyle: TextStyle(color: Color(0xFFCBD5E1)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: genreCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Genre / Tag',
                  labelStyle: TextStyle(color: Color(0xFFCBD5E1)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: countryCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Country',
                  labelStyle: TextStyle(color: Color(0xFFCBD5E1)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFFCBD5E1))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty || urlCtrl.text.trim().isEmpty) return;

              final station = RadioStation(
                id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
                name: nameCtrl.text.trim(),
                streamUrl: urlCtrl.text.trim(),
                genre: genreCtrl.text.trim().isNotEmpty ? genreCtrl.text.trim() : 'Custom',
                country: countryCtrl.text.trim().isNotEmpty ? countryCtrl.text.trim() : 'User',
                bitrate: 'Custom',
                description: 'User custom direct radio stream',
              );

              setState(() {
                _customStations.insert(0, station);
              });
              StationService.saveCustomStations(_customStations);
              _audio.playStation(station);
              Navigator.pop(ctx);
            },
            child: const Text('Save & Play'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        elevation: 0,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/app_logo.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            RichText(
              text: const TextSpan(
                text: 'BARU',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
                children: [
                  TextSpan(
                    text: 'RADIO',
                    style: TextStyle(
                      color: Color(0xFF3B82F6),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Drive / Car Mode',
            icon: const Icon(Icons.directions_car_rounded, color: Colors.white),
            onPressed: () {
              final presets = [
                ..._favorites,
                ..._curatedStations,
              ];
              final seen = <String>{};
              final unique = presets.where((s) => seen.add(s.id)).toList();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CarModeScreen(
                    presets: unique,
                    onPrevious: () => _playRelativeStation(-1),
                    onNext: () => _playRelativeStation(1),
                    isFavorite: _isFavorite,
                    onToggleFavorite: _toggleFavorite,
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Audio Equalizer',
            icon: const Icon(Icons.equalizer_rounded, color: Colors.white),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                backgroundColor: Colors.transparent,
                isScrollControlled: true,
                builder: (_) => const EqualizerModal(),
              );
            },
          ),
          IconButton(
            tooltip: 'Wake-Up Alarm',
            icon: AnimatedBuilder(
              animation: _alarm,
              builder: (context, child) {
                return Stack(
                  children: [
                    const Icon(Icons.alarm_rounded, color: Colors.white),
                    if (_alarm.enabled)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFBBF24),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                backgroundColor: Colors.transparent,
                isScrollControlled: true,
                builder: (_) => AlarmModal(
                  availableStations: [..._favorites, ..._curatedStations, ..._customStations],
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Sleep Timer',
            icon: AnimatedBuilder(
              animation: _audio,
              builder: (context, child) {
                final hasTimer = _audio.remainingSleepTime != null;
                return Stack(
                  children: [
                    const Icon(Icons.timer_outlined, color: Colors.white),
                    if (hasTimer)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFBBF24),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                backgroundColor: Colors.transparent,
                isScrollControlled: true,
                builder: (_) => const SleepTimerModal(),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: AnimatedBuilder(
              animation: _updater,
              builder: (context, _) {
                return Stack(
                  children: [
                    const Icon(Icons.more_vert_rounded, color: Colors.white),
                    if (_updater.hasAppUpdate)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFBBF24),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            color: const Color(0xFF0D1117),
            onSelected: (val) {
              if (val == 'recordings') {
                showModalBottomSheet(
                  context: context,
                  backgroundColor: Colors.transparent,
                  isScrollControlled: true,
                  builder: (_) => const RecordingsModal(),
                );
              } else if (val == 'played') {
                _openPlayedTracksModal();
              } else if (val == 'download') {
                _openDownloadAudioModal();
              } else if (val == 'custom') {
                _showAddCustomDialog();
              } else if (val == 'updates') {
                _openUpdatesModal();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'played',
                child: Row(
                  children: [
                    Icon(Icons.queue_music_rounded, color: Color(0xFF38BDF8), size: 20),
                    SizedBox(width: 10),
                    Text('Music Played', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'download',
                child: Row(
                  children: [
                    Icon(Icons.download_for_offline_rounded, color: Color(0xFF3B82F6), size: 20),
                    SizedBox(width: 10),
                    Text('Download Audio', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'recordings',
                child: Row(
                  children: [
                    Icon(Icons.library_music_rounded, color: Color(0xFF3B82F6), size: 20),
                    SizedBox(width: 10),
                    Text('Saved Recordings', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'custom',
                child: Row(
                  children: [
                    Icon(Icons.add_link_rounded, color: Colors.white, size: 20),
                    SizedBox(width: 10),
                    Text('Add Custom Stream', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'updates',
                child: Row(
                  children: [
                    const Icon(Icons.cloud_sync_rounded, color: Color(0xFF38BDF8), size: 20),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Online Updates', style: TextStyle(color: Colors.white)),
                    ),
                    if (_updater.hasAppUpdate)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBBF24).withAlpha(45),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'NEW',
                          style: TextStyle(
                            color: Color(0xFFFBBF24),
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          AnimatedBuilder(
            animation: _updater,
            builder: (context, _) {
              final release = _updater.availableUpdate;
              if (release == null) return const SizedBox.shrink();
              return GestureDetector(
                onTap: _openUpdatesModal,
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withAlpha(35),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFBBF24).withAlpha(110)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.system_update_rounded, color: Color(0xFFFBBF24), size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Baruradio ${release.version.displayLabel} available — Tap to update online',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: Color(0xFFFBBF24), size: 18),
                    ],
                  ),
                ),
              );
            },
          ),
          // Top Hero Now Playing Card
          _buildHeroNowPlaying(),

          // Tabs & Search Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D1117),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withAlpha(25)),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor: const Color(0xFFCBD5E1),
                      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                      tabs: [
                        const Tab(text: 'Curated'),
                        const Tab(text: 'Worldwide'),
                        Tab(text: 'Favorites (${_favorites.length})'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF0D1117),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withAlpha(25)),
              ),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF9CA3AF), size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: Color(0xFF9CA3AF), size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _searchDebounce?.cancel();
                            setState(() => _searchQuery = '');
                            if (_tabController.index == 1) {
                              _searchGlobal();
                            }
                          },
                        )
                      : null,
                  hintText: 'Search station, genre, or country...',
                  hintStyle: const TextStyle(color: Color(0xFF6B7280), fontSize: 13),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: (val) {
                  setState(() => _searchQuery = val.trim());
                  if (_tabController.index == 1) {
                    _searchDebounce?.cancel();
                    _searchDebounce = Timer(const Duration(milliseconds: 450), () {
                      if (mounted) _searchGlobal();
                    });
                  }
                },
              ),
            ),
          ),

          // Genre Chips (for Curated tab) or Country Chips (for Worldwide tab)
          if (_tabController.index == 0)
            SizedBox(
              height: 38,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _genres.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final g = _genres[i];
                  final isSel = _selectedGenre == g;
                  return ChoiceChip(
                    label: Text(g),
                    selected: isSel,
                    onSelected: (_) => setState(() => _selectedGenre = g),
                    backgroundColor: const Color(0xFF0D1117),
                    selectedColor: const Color(0xFF2563EB),
                    labelStyle: TextStyle(
                      color: isSel ? Colors.white : const Color(0xFFCBD5E1),
                      fontSize: 12,
                      fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSel ? Colors.white : Colors.white.withAlpha(25),
                      ),
                    ),
                  );
                },
              ),
            )
          else if (_tabController.index == 1)
            SizedBox(
              height: 38,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _worldCountries.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final item = _worldCountries[i];
                  final code = item['code']!;
                  final isSel = _selectedWorldCountry == code;
                  return ChoiceChip(
                    label: Text(item['label']!),
                    selected: isSel,
                    onSelected: (_) {
                      setState(() => _selectedWorldCountry = code);
                      _searchGlobal();
                    },
                    backgroundColor: const Color(0xFF0D1117),
                    selectedColor: const Color(0xFF2563EB),
                    labelStyle: TextStyle(
                      color: isSel ? Colors.white : const Color(0xFFCBD5E1),
                      fontSize: 12,
                      fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSel ? Colors.white : Colors.white.withAlpha(25),
                      ),
                    ),
                  );
                },
              ),
            ),

          // Main Station List
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildCuratedTab(),
                _buildGlobalTab(),
                _buildStationListView(_getFilteredFavorites()),
              ],
            ),
          ),

          // Bottom Mini Player
          const MiniPlayer(),
        ],
      ),
    );
  }

  Widget _buildHeroNowPlaying() {
    return AnimatedBuilder(
      animation: _audio,
      builder: (context, _) {
        final station = _audio.currentStation;
        if (station == null) return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0B1A33),
                Color(0xFF06090F),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF2563EB).withAlpha(150),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2563EB).withAlpha(55),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StationLogo(
                    station: station,
                    size: 72,
                    borderRadius: 14,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [
                            _badge(station.genre, const Color(0xFF38BDF8)),
                            _badge(station.country, Colors.white),
                            _badge(station.bitrate, const Color(0xFFFBBF24)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          station.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _audio.errorMessage ??
                              (_audio.isBuffering
                                  ? 'Buffering live stream...'
                                  : (_audio.nowPlayingTitle != null
                                      ? '♪ ${_audio.nowPlayingTitle}'
                                      : station.description)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _audio.errorMessage != null
                                ? const Color(0xFFF87171)
                                : (_audio.nowPlayingTitle != null
                                    ? const Color(0xFF38BDF8)
                                    : const Color(0xFFCBD5E1)),
                            fontSize: 11.5,
                            fontWeight: _audio.nowPlayingTitle != null
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isFavorite(station.id)
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _isFavorite(station.id)
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFF9CA3AF),
                    ),
                    onPressed: () => _toggleFavorite(station),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Dynamic Visualizer Bars
              SizedBox(
                height: 36,
                child: VisualizerBars(
                  isPlaying: _audio.isPlaying,
                  barCount: 28,
                  primaryColor: const Color(0xFF2563EB),
                  secondaryColor: const Color(0xFF38BDF8),
                ),
              ),
              const SizedBox(height: 10),
              // Controls Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Volume control
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          icon: Icon(
                            _audio.volume == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                            color: const Color(0xFFCBD5E1),
                            size: 20,
                          ),
                          onPressed: () => _audio.setVolume(_audio.volume > 0 ? 0 : 0.8),
                        ),
                        SizedBox(
                          width: 58,
                          child: SliderTheme(
                            data: SliderThemeData(
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                              trackHeight: 3,
                              activeTrackColor: const Color(0xFF2563EB),
                              inactiveTrackColor: Colors.white.withAlpha(35),
                              thumbColor: Colors.white,
                            ),
                            child: Slider(
                              value: _audio.volume,
                              onChanged: (v) => _audio.setVolume(v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Record Button
                  AnimatedBuilder(
                    animation: _recorder,
                    builder: (context, child) {
                      final isRec = _recorder.isRecording;
                      final dur = _recorder.recordingDuration;
                      final sec = (dur.inSeconds % 60).toString().padLeft(2, '0');
                      final min = dur.inMinutes.toString().padLeft(2, '0');
                      return InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () async {
                          if (isRec) {
                            final saved = await _recorder.stopRecording();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  saved != null
                                      ? 'Saved recording (${saved.formattedSize})'
                                      : 'Recording stopped',
                                ),
                                action: SnackBarAction(
                                  label: 'Listen',
                                  onPressed: () {
                                    showModalBottomSheet(
                                      context: context,
                                      backgroundColor: Colors.transparent,
                                      isScrollControlled: true,
                                      builder: (_) => const RecordingsModal(),
                                    );
                                  },
                                ),
                              ),
                            );
                          } else if (!_audio.isPlayingLocalFile) {
                            await _recorder.startRecording(station);
                          }
                        },
                        onLongPress: () {
                          showModalBottomSheet(
                            context: context,
                            backgroundColor: Colors.transparent,
                            isScrollControlled: true,
                            builder: (_) => const RecordingsModal(),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isRec
                                ? Colors.red.withAlpha(50)
                                : Colors.white.withAlpha(15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isRec
                                  ? Colors.redAccent
                                  : Colors.white.withAlpha(30),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isRec
                                    ? Icons.stop_rounded
                                    : Icons.fiber_manual_record_rounded,
                                color: isRec ? Colors.redAccent : const Color(0xFF3B82F6),
                                size: 15,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isRec ? '$min:$sec' : 'REC',
                                style: TextStyle(
                                  color: isRec ? Colors.redAccent : Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: isRec ? 'monospace' : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  // Transport Buttons
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.skip_previous_rounded, color: Colors.white),
                        onPressed: () => _playRelativeStation(-1),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          shape: const CircleBorder(),
                          padding: const EdgeInsets.all(12),
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 6,
                          shadowColor: const Color(0xFF2563EB).withAlpha(160),
                        ),
                        onPressed: () => _audio.togglePlayPause(),
                        child: _audio.isBuffering
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                _audio.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 28,
                              ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
                        onPressed: () => _playRelativeStation(1),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Music Played & Download Audio Action Bar
              Row(
                children: [
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _playedTracks,
                      builder: (context, _) {
                        final count = _playedTracks.tracks.length;
                        return OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withAlpha(10),
                            side: BorderSide(color: Colors.white.withAlpha(30)),
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _openPlayedTracksModal,
                          icon: const Icon(
                            Icons.queue_music_rounded,
                            color: Color(0xFF38BDF8),
                            size: 17,
                          ),
                          label: Text(
                            count > 0 ? 'Music Played ($count)' : 'Music Played',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB).withAlpha(220),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _openDownloadAudioModal,
                      icon: const Icon(Icons.download_rounded, size: 17),
                      label: const Text(
                        'Download Audio',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(60), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildCuratedTab() {
    final filtered = _getFilteredCurated();
    if (_recentStations.isEmpty || _searchQuery.isNotEmpty) {
      return _buildStationListView(filtered);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              const Icon(Icons.history_rounded, color: Color(0xFF3B82F6), size: 16),
              const SizedBox(width: 6),
              const Text(
                'Recently Played',
                style: TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                '${filtered.length} stations',
                style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 54,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _recentStations.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final s = _recentStations[i];
              final isPlaying = _audio.currentStation?.id == s.id;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _audio.playStation(s),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isPlaying ? const Color(0xFF0A1628) : const Color(0xFF0D1117),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isPlaying
                          ? const Color(0xFF2563EB)
                          : Colors.white.withAlpha(25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StationLogo(station: s, size: 32, borderRadius: 7),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(child: _buildStationListView(filtered)),
      ],
    );
  }

  Widget _buildGlobalTab() {
    if (_isLoadingGlobal) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF2563EB)),
      );
    }
    if (_globalSearchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.travel_explore_rounded, color: Color(0xFF6B7280), size: 48),
            const SizedBox(height: 12),
            const Text(
              'Search worldwide radio stations',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter a station name, style or city above',
              style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.search, size: 18),
              label: const Text('Discover Trending'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
              onPressed: _searchGlobal,
            ),
          ],
        ),
      );
    }
    return _buildStationListView(_globalSearchResults);
  }

  Widget _buildStationListView(List<RadioStation> list) {
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No stations found.',
          style: TextStyle(color: Color(0xFF9CA3AF)),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final station = list[i];
        final isCurPlaying = _audio.currentStation?.id == station.id;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isCurPlaying
                ? const Color(0xFF0B1A33)
                : const Color(0xFF0D1117),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCurPlaying
                  ? const Color(0xFF2563EB)
                  : Colors.white.withAlpha(32),
              width: 1.2,
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            onTap: () => _audio.playStation(station),
            leading: StationLogo(
              station: station,
              size: 46,
              borderRadius: 10,
            ),
            title: Text(
              station.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isCurPlaying ? const Color(0xFF38BDF8) : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            subtitle: Text(
              '${station.genre} • ${station.country}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 11.5),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    _isFavorite(station.id)
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: _isFavorite(station.id)
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFF6B7280),
                    size: 20,
                  ),
                  onPressed: () => _toggleFavorite(station),
                ),
                Icon(
                  isCurPlaying && _audio.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_fill_rounded,
                  color: isCurPlaying
                      ? const Color(0xFF2563EB)
                      : Colors.white70,
                  size: 32,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
