import 'package:flutter/material.dart';
import '../services/audio_service.dart';
import '../services/recording_service.dart';

class DownloadAudioModal extends StatefulWidget {
  const DownloadAudioModal({super.key});

  @override
  State<DownloadAudioModal> createState() => _DownloadAudioModalState();
}

class _DownloadAudioModalState extends State<DownloadAudioModal> {
  final RecordingService _recorder = RecordingService();
  final RadioAudioManager _audio = RadioAudioManager();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  bool _saveToPhoneMusic = true;

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_recorder, _audio]),
      builder: (context, _) {
        final station = _audio.currentStation;
        final isRec = _recorder.isRecording;
        final isDl = _recorder.isDownloadingAudio;
        final canCaptureLive = station != null && !_audio.isPlayingLocalFile;
        final dur = _recorder.recordingDuration;
        final sec = (dur.inSeconds % 60).toString().padLeft(2, '0');
        final min = dur.inMinutes.toString().padLeft(2, '0');

        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF0D1117),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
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
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withAlpha(35),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.download_for_offline_rounded,
                        color: Color(0xFF38BDF8),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Download Audio',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Save live radio or direct MP3/AAC links to phone Music',
                            style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Live station audio capture & save to phone Music
                if (canCaptureLive)
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF000000),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isRec ? Colors.redAccent : Colors.white.withAlpha(24),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.podcasts_rounded, color: Color(0xFF38BDF8), size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Live Stream: ${station.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (isRec)
                              Text(
                                '$min:$sec',
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isRec
                              ? 'Capturing live audio (${(_recorder.recordedBytes / 1024).toStringAsFixed(0)} KB)...'
                              : (_audio.nowPlayingTitle != null
                                  ? 'Now playing: ${_audio.nowPlayingTitle}'
                                  : 'Capture playing radio and save straight to Music/Baruradio.'),
                          style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: isRec ? Colors.redAccent : const Color(0xFF2563EB),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              if (isRec) {
                                final saved = await _recorder.stopRecording();
                                String? exportedPath;
                                if (saved != null) {
                                  exportedPath = await _recorder.exportClipToPhoneMusic(saved);
                                }
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      exportedPath != null
                                          ? 'Saved audio to $exportedPath'
                                          : (saved != null
                                              ? 'Saved ${saved.displayName} (${saved.formattedSize})'
                                              : 'Capture stopped'),
                                    ),
                                    backgroundColor: const Color(0xFF2563EB),
                                  ),
                                );
                              } else {
                                await _recorder.startRecording(station);
                              }
                            },
                            icon: Icon(
                              isRec ? Icons.save_alt_rounded : Icons.download_rounded,
                              size: 18,
                            ),
                            label: Text(
                              isRec
                                  ? 'Stop & Download to Phone'
                                  : 'Download Playing Radio',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Direct audio URL download card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF000000),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withAlpha(24)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.link_rounded, color: Color(0xFFFBBF24), size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Download Audio Link (.mp3, .aac, .m4a)',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _urlController,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        keyboardType: TextInputType.url,
                        decoration: InputDecoration(
                          hintText: 'https://example.com/song.mp3',
                          hintStyle: const TextStyle(color: Color(0xFF6B7280)),
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xFF0D1117),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _titleController,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Track name (optional)',
                          hintStyle: const TextStyle(color: Color(0xFF6B7280)),
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xFF0D1117),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      CheckboxListTile(
                        value: _saveToPhoneMusic,
                        onChanged: isDl
                            ? null
                            : (v) => setState(() => _saveToPhoneMusic = v ?? true),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: const Color(0xFF2563EB),
                        title: const Text(
                          'Also save to phone Music/Baruradio folder',
                          style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                        ),
                      ),
                      if (isDl) ...[
                        LinearProgressIndicator(
                          value: _recorder.downloadProgress > 0 ? _recorder.downloadProgress : null,
                          backgroundColor: const Color(0xFF1E293B),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _recorder.downloadStatus,
                          style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 12),
                        ),
                      ] else if (_recorder.downloadError != null) ...[
                        Text(
                          _recorder.downloadError!,
                          style: const TextStyle(color: Color(0xFFF87171), fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                      ],
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: isDl
                              ? null
                              : () async {
                                  final clip = await _recorder.downloadAudioFromUrl(
                                    url: _urlController.text,
                                    title: _titleController.text,
                                    saveToPhoneMusic: _saveToPhoneMusic,
                                  );
                                  if (!context.mounted) return;
                                  if (clip != null) {
                                    _urlController.clear();
                                    _titleController.clear();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Downloaded ${clip.displayName} (${clip.formattedSize})',
                                        ),
                                        backgroundColor: const Color(0xFF2563EB),
                                      ),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.cloud_download_rounded, size: 18),
                          label: Text(isDl ? 'Downloading...' : 'Download Audio'),
                        ),
                      ),
                    ],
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
