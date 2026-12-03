import 'package:flutter/material.dart';
import '../services/audio_service.dart';
import 'station_logo.dart';
import 'visualizer_bars.dart';

class MiniPlayer extends StatelessWidget {
  final VoidCallback? onTap;

  const MiniPlayer({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final audio = RadioAudioManager();

    return AnimatedBuilder(
      animation: audio,
      builder: (context, _) {
        final station = audio.currentStation;
        if (station == null) return const SizedBox.shrink();

        return GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0D1117).withAlpha(245),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: audio.isPlaying
                    ? const Color(0xFF2563EB).withAlpha(180)
                    : Colors.white.withAlpha(30),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(160),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                StationLogo(
                  station: station,
                  size: 44,
                  borderRadius: 10,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              station.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: audio.isPlaying
                                  ? const Color(0xFFF59E0B).withAlpha(38)
                                  : Colors.white.withAlpha(20),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: audio.isPlaying
                                    ? const Color(0xFFFBBF24)
                                    : Colors.white54,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              audio.isPlaying ? 'LIVE' : 'PAUSED',
                              style: TextStyle(
                                color: audio.isPlaying
                                    ? const Color(0xFFFBBF24)
                                    : Colors.white70,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        audio.nowPlayingTitle ?? '${station.genre} • ${station.country}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: audio.nowPlayingTitle != null
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFFCBD5E1),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 36,
                  height: 24,
                  child: VisualizerBars(
                    isPlaying: audio.isPlaying,
                    barCount: 7,
                    primaryColor: const Color(0xFF2563EB),
                    secondaryColor: const Color(0xFF38BDF8),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => audio.togglePlayPause(),
                  icon: audio.isBuffering
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Color(0xFF3B82F6),
                          ),
                        )
                      : Icon(
                          audio.isPlaying
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_fill_rounded,
                          color: const Color(0xFF2563EB),
                          size: 38,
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
