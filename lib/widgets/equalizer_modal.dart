import 'package:flutter/material.dart';
import '../services/audio_service.dart';

class EqualizerModal extends StatelessWidget {
  const EqualizerModal({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = RadioAudioManager();

    return AnimatedBuilder(
      animation: audio,
      builder: (context, _) {
        final bands = audio.eqBands;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: const BoxDecoration(
            color: Color(0xFF0D1117),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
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
                        color: Colors.white.withAlpha(60),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Icon(Icons.equalizer_rounded, color: Color(0xFF3B82F6), size: 24),
                      const SizedBox(width: 10),
                      const Text(
                        'Audio Equalizer',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          const Text(
                            'Boost',
                            style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                          ),
                          Switch(
                            value: audio.loudnessBoost,
                            activeThumbColor: const Color(0xFF3B82F6),
                            onChanged: (v) => audio.setLoudnessBoost(v),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pick a preset or tune bands manually while audio is playing.',
                    style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12.5),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: RadioAudioManager.equalizerPresets.keys.map((preset) {
                      final isSel = audio.selectedPreset == preset;
                      return ChoiceChip(
                        label: Text(preset),
                        selected: isSel,
                        onSelected: (_) => audio.applyEqualizerPreset(preset),
                        backgroundColor: const Color(0xFF161B22),
                        selectedColor: const Color(0xFF2563EB),
                        labelStyle: TextStyle(
                          color: isSel ? Colors.white : const Color(0xFFCBD5E1),
                          fontSize: 12,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: isSel
                                ? Colors.white
                                : Colors.white.withAlpha(25),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  if (bands.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, color: Color(0xFF3B82F6), size: 18),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Start playing a station to unlock live frequency band sliders.',
                              style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: bands.map((band) {
                        final hz = band.centerFrequency;
                        final label = hz >= 1000
                            ? '${(hz / 1000).toStringAsFixed(1)} kHz'
                            : '${hz.round()} Hz';
                        return Row(
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(
                                label,
                                style: const TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11.5,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                            Expanded(
                              child: StreamBuilder<double>(
                                stream: band.gainStream,
                                initialData: band.gain,
                                builder: (context, snap) {
                                  final g = (snap.data ?? 0.0).clamp(audio.minEqDb, audio.maxEqDb);
                                  return Slider(
                                    value: g,
                                    min: audio.minEqDb,
                                    max: audio.maxEqDb,
                                    activeColor: const Color(0xFF2563EB),
                                    inactiveColor: Colors.white.withAlpha(30),
                                    onChanged: (v) => audio.setBandGain(band.index, v),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
