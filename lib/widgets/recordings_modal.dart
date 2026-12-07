import 'package:flutter/material.dart';
import '../services/audio_service.dart';
import '../services/recording_service.dart';

class RecordingsModal extends StatefulWidget {
  const RecordingsModal({super.key});

  @override
  State<RecordingsModal> createState() => _RecordingsModalState();
}

class _RecordingsModalState extends State<RecordingsModal> {
  final RecordingService _recorder = RecordingService();
  final RadioAudioManager _audio = RadioAudioManager();

  @override
  void initState() {
    super.initState();
    _recorder.loadRecordings();
  }

  String _formatDate(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month}/${dt.year} $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_recorder, _audio]),
      builder: (context, _) {
        final clips = _recorder.clips;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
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
                      color: Colors.white.withAlpha(60),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.library_music_rounded, color: Color(0xFF3B82F6), size: 24),
                    const SizedBox(width: 10),
                    const Text(
                      'Saved Recordings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${clips.length} clips',
                      style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (clips.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Column(
                        children: const [
                          Icon(Icons.fiber_manual_record_outlined, color: Color(0xFF6B7280), size: 42),
                          SizedBox(height: 10),
                          Text(
                            'No recordings yet',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tap the Record button on the player to save a broadcast.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: clips.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final clip = clips[i];
                        final isPlayingThis = _audio.isPlayingLocalFile &&
                            _audio.currentStation?.streamUrl == clip.file.path;

                        return Container(
                          decoration: BoxDecoration(
                            color: isPlayingThis
                                ? const Color(0xFF0A1628)
                                : const Color(0xFF161B22),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isPlayingThis
                                  ? const Color(0xFF2563EB)
                                  : Colors.white.withAlpha(20),
                            ),
                          ),
                          child: ListTile(
                            onTap: () => _audio.playLocalRecording(clip.file.path, clip.displayName),
                            leading: Icon(
                              isPlayingThis && _audio.isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              color: const Color(0xFF2563EB),
                              size: 36,
                            ),
                            title: Text(
                              clip.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              '${clip.formattedSize} • ${_formatDate(clip.modifiedAt)}',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Download to phone Music',
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    color: Color(0xFF38BDF8),
                                  ),
                                  onPressed: () async {
                                    final savedPath = await _recorder.exportClipToPhoneMusic(clip);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          savedPath != null
                                              ? 'Saved to $savedPath'
                                              : 'Could not export audio',
                                        ),
                                        backgroundColor: savedPath != null
                                            ? const Color(0xFF2563EB)
                                            : const Color(0xFF334155),
                                      ),
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Color(0xFFF87171),
                                  ),
                                  onPressed: () => _recorder.deleteRecording(clip),
                                ),
                              ],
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
