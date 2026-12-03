import 'package:flutter/material.dart';
import '../models/station.dart';
import '../services/audio_service.dart';
import '../widgets/station_logo.dart';
import '../widgets/visualizer_bars.dart';

class CarModeScreen extends StatelessWidget {
  final List<RadioStation> presets;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final bool Function(String id) isFavorite;
  final void Function(RadioStation station) onToggleFavorite;

  const CarModeScreen({
    super.key,
    required this.presets,
    required this.onPrevious,
    required this.onNext,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final audio = RadioAudioManager();
    final quickPresets = presets.take(6).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Row(
          children: [
            Icon(Icons.directions_car_rounded, color: Color(0xFF3B82F6), size: 24),
            SizedBox(width: 8),
            Text(
              'DRIVE MODE',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
      body: AnimatedBuilder(
        animation: audio,
        builder: (context, _) {
          final station = audio.currentStation ?? (quickPresets.isNotEmpty ? quickPresets.first : null);
          if (station == null) return const SizedBox.shrink();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: [
                  const Spacer(),
                  StationLogo(
                    station: station,
                    size: 120,
                    borderRadius: 24,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    station.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    audio.nowPlayingTitle ?? '${station.genre} • ${station.country}',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: audio.nowPlayingTitle != null
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFFCBD5E1),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 36,
                    child: VisualizerBars(
                      isPlaying: audio.isPlaying,
                      barCount: 24,
                      primaryColor: const Color(0xFF2563EB),
                      secondaryColor: const Color(0xFF38BDF8),
                    ),
                  ),
                  const Spacer(),
                  // Oversized Touch Controls for Driving
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _bigCircleButton(
                        icon: Icons.skip_previous_rounded,
                        size: 64,
                        iconSize: 36,
                        bg: const Color(0xFF0D1117),
                        onTap: onPrevious,
                      ),
                      _bigCircleButton(
                        icon: audio.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 88,
                        iconSize: 48,
                        bg: const Color(0xFF2563EB),
                        isLoading: audio.isBuffering,
                        onTap: () => audio.togglePlayPause(),
                      ),
                      _bigCircleButton(
                        icon: Icons.skip_next_rounded,
                        size: 64,
                        iconSize: 36,
                        bg: const Color(0xFF0D1117),
                        onTap: onNext,
                      ),
                      StatefulBuilder(
                        builder: (context, setFavState) {
                          final fav = isFavorite(station.id);
                          return _bigCircleButton(
                            icon: fav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 56,
                            iconSize: 28,
                            iconColor: fav
                                ? const Color(0xFFFBBF24)
                                : Colors.white,
                            bg: const Color(0xFF0D1117),
                            onTap: () {
                              onToggleFavorite(station);
                              setFavState(() {});
                            },
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Quick 6-Preset Grid
                  if (quickPresets.isNotEmpty)
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 2.1,
                      ),
                      itemCount: quickPresets.length,
                      itemBuilder: (ctx, i) {
                        final p = quickPresets[i];
                        final active = p.id == station.id;
                        return ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: active
                                ? const Color(0xFF2563EB)
                                : const Color(0xFF0D1117),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: active
                                    ? Colors.white
                                    : Colors.white.withAlpha(30),
                              ),
                            ),
                          ),
                          onPressed: () => audio.playStation(p),
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _bigCircleButton({
    required IconData icon,
    required double size,
    required double iconSize,
    required Color bg,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
    bool isLoading = false,
  }) {
    return SizedBox(
      width: size,
      height: size,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
          backgroundColor: bg,
          foregroundColor: iconColor,
          elevation: 6,
        ),
        onPressed: onTap,
        child: isLoading
            ? const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
              )
            : Icon(icon, size: iconSize, color: iconColor),
      ),
    );
  }
}
