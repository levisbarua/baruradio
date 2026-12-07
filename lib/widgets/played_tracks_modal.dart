import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/station.dart';
import '../services/audio_service.dart';
import '../services/played_tracks_service.dart';
import '../services/station_service.dart';

class PlayedTracksModal extends StatefulWidget {
  final List<RadioStation> availableStations;
  final void Function(RadioStation station) onPlayStation;

  const PlayedTracksModal({
    super.key,
    required this.availableStations,
    required this.onPlayStation,
  });

  @override
  State<PlayedTracksModal> createState() => _PlayedTracksModalState();
}

class _PlayedTracksModalState extends State<PlayedTracksModal> {
  final PlayedTracksService _tracks = PlayedTracksService();
  final RadioAudioManager _audio = RadioAudioManager();
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tracks.init();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month} $h:$m';
  }

  void _tuneTrackStation(PlayedTrack track) {
    final found = StationService.findStationById(
          track.stationId,
          widget.availableStations,
        ) ??
        RadioStation(
          id: track.stationId.isNotEmpty ? track.stationId : 'played-${track.id}',
          name: track.stationName,
          genre: 'Radio',
          country: 'Kenya',
          bitrate: 'Live',
          streamUrl: track.streamUrl,
        );
    if (found.streamUrl.isNotEmpty) {
      widget.onPlayStation(found);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_tracks, _audio]),
      builder: (context, _) {
        final items = _tracks.tracks.where((t) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return t.title.toLowerCase().contains(q) ||
              t.stationName.toLowerCase().contains(q);
        }).toList();

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFF0D1117),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.queue_music_rounded, color: Color(0xFF38BDF8), size: 22),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Music Played',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '${_tracks.tracks.length} tracks',
                      style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                    ),
                    if (_tracks.tracks.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => _tracks.clearHistory(),
                        child: const Text(
                          'Clear',
                          style: TextStyle(color: Color(0xFFF87171), fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_audio.nowPlayingTitle != null && _audio.currentStation != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withAlpha(35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF38BDF8).withAlpha(110)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.graphic_eq_rounded, color: Color(0xFFFBBF24), size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _audio.nowPlayingTitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                'Now on ${_audio.currentStation!.name}',
                                style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy song name',
                          icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _audio.nowPlayingTitle!));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Copied "${_audio.nowPlayingTitle!}"')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search played song or station...',
                    hintStyle: const TextStyle(color: Color(0xFF6B7280), fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF9CA3AF), size: 18),
                    filled: true,
                    fillColor: const Color(0xFF000000),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withAlpha(24)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withAlpha(24)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.music_note_rounded, color: Color(0xFF6B7280), size: 38),
                          SizedBox(height: 8),
                          Text(
                            'No songs logged yet',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tracks broadcast by radio stations appear here automatically as you listen.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final track = items[i];
                        final artist = track.displayArtist;
                        return Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF000000),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withAlpha(20)),
                          ),
                          child: ListTile(
                            dense: true,
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: track.title));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Copied "${track.title}"')),
                              );
                            },
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB).withAlpha(35),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.music_note_rounded,
                                color: Color(0xFF38BDF8),
                                size: 20,
                              ),
                            ),
                            title: Text(
                              track.displayTrack,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              artist != null
                                  ? '$artist • ${track.stationName} • ${_formatTime(track.playedAt)}'
                                  : '${track.stationName} • ${_formatTime(track.playedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                            ),
                            trailing: IconButton(
                              tooltip: 'Play ${track.stationName}',
                              icon: const Icon(Icons.play_arrow_rounded, color: Color(0xFF38BDF8)),
                              onPressed: () => _tuneTrackStation(track),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
