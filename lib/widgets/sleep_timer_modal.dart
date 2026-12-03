import 'package:flutter/material.dart';
import '../services/audio_service.dart';

class SleepTimerModal extends StatelessWidget {
  const SleepTimerModal({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = RadioAudioManager();

    return AnimatedBuilder(
      animation: audio,
      builder: (context, _) {
        final remaining = audio.remainingSleepTime;
        final hasActiveTimer = remaining != null && remaining.inSeconds > 0;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Icon(Icons.timer_outlined, color: Color(0xFF3B82F6), size: 24),
                    const SizedBox(width: 10),
                    const Text(
                      'Sleep Timer',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    if (hasActiveTimer)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withAlpha(35),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFBBF24)),
                        ),
                        child: Text(
                          '${remaining.inMinutes}:${(remaining.inSeconds % 60).toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            color: Color(0xFFFBBF24),
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Automatically stop music playback after selected time.',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _timerOption(context, audio, 5, '5 Minutes'),
                    _timerOption(context, audio, 15, '15 Minutes'),
                    _timerOption(context, audio, 30, '30 Minutes'),
                    _timerOption(context, audio, 45, '45 Minutes'),
                    _timerOption(context, audio, 60, '60 Minutes'),
                    _timerOption(context, audio, 90, '90 Minutes'),
                    if (hasActiveTimer) _extendOption(context, audio, 5),
                    if (hasActiveTimer) _cancelOption(context, audio),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _timerOption(BuildContext context, RadioAudioManager audio, int minutes, String label) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF161B22),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.white.withAlpha(25)),
        ),
      ),
      onPressed: () {
        audio.setSleepTimer(minutes);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sleep timer set for $minutes minutes'),
            backgroundColor: const Color(0xFF2563EB),
            duration: const Duration(seconds: 2),
          ),
        );
      },
      child: Text(label),
    );
  }

  Widget _extendOption(BuildContext context, RadioAudioManager audio, int extraMinutes) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF2563EB).withAlpha(45),
        foregroundColor: const Color(0xFF60A5FA),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: const Color(0xFF3B82F6).withAlpha(140)),
        ),
      ),
      onPressed: () {
        audio.extendSleepTimer(extraMinutes);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Added $extraMinutes minutes to sleep timer'),
            backgroundColor: const Color(0xFF2563EB),
            duration: const Duration(seconds: 2),
          ),
        );
      },
      child: Text('+$extraMinutes Min'),
    );
  }

  Widget _cancelOption(BuildContext context, RadioAudioManager audio) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.red.withAlpha(30),
        foregroundColor: const Color(0xFFF87171),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.red.withAlpha(80)),
        ),
      ),
      onPressed: () {
        audio.setSleepTimer(0);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sleep timer turned off'),
            duration: Duration(seconds: 2),
          ),
        );
      },
      child: const Text('Turn Off Timer'),
    );
  }
}
