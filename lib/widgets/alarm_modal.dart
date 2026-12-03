import 'package:flutter/material.dart';
import '../models/station.dart';
import '../services/alarm_service.dart';
import '../services/station_service.dart';

class AlarmModal extends StatefulWidget {
  final List<RadioStation> availableStations;

  const AlarmModal({super.key, required this.availableStations});

  @override
  State<AlarmModal> createState() => _AlarmModalState();
}

class _AlarmModalState extends State<AlarmModal> {
  final RadioAlarmService _alarm = RadioAlarmService();
  late TimeOfDay _selectedTime;
  late RadioStation _selectedStation;
  late bool _enabled;

  @override
  void initState() {
    super.initState();
    _selectedTime = _alarm.time;
    _enabled = _alarm.enabled;
    final list = widget.availableStations.isNotEmpty
        ? widget.availableStations
        : StationService.curatedStations;
    _selectedStation = list.firstWhere(
      (s) => s.id == _alarm.stationId,
      orElse: () => list.first,
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stations = widget.availableStations.isNotEmpty
        ? widget.availableStations
        : StationService.curatedStations;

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
                const Icon(Icons.alarm_rounded, color: Color(0xFFFBBF24), size: 24),
                const SizedBox(width: 10),
                const Text(
                  'Radio Wake-Up Alarm',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Switch(
                  value: _enabled,
                  activeThumbColor: const Color(0xFFFBBF24),
                  onChanged: (v) => setState(() => _enabled = v),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Automatically open Baruradio and start your chosen station at this time.',
              style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12.5),
            ),
            const SizedBox(height: 18),
            InkWell(
              onTap: _pickTime,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withAlpha(25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.access_time_rounded, color: Color(0xFF3B82F6)),
                    const SizedBox(width: 12),
                    const Text(
                      'Wake-Up Time',
                      style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13.5),
                    ),
                    const Spacer(),
                    Text(
                      _selectedTime.format(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF161B22),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withAlpha(25)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  dropdownColor: const Color(0xFF161B22),
                  value: stations.any((s) => s.id == _selectedStation.id)
                      ? _selectedStation.id
                      : stations.first.id,
                  items: stations.map((s) {
                    return DropdownMenuItem<String>(
                      value: s.id,
                      child: Text(
                        '${s.name} (${s.country})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      ),
                    );
                  }).toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    final found = stations.firstWhere((s) => s.id == id);
                    setState(() => _selectedStation = found);
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  _enabled
                      ? 'Save Alarm (${_selectedTime.format(context)})'
                      : 'Save (Alarm Off)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  await _alarm.setAlarm(
                    enabled: _enabled,
                    time: _selectedTime,
                    station: _selectedStation,
                  );
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        _enabled
                            ? 'Alarm set for ${_selectedTime.format(context)} — ${_selectedStation.name}'
                            : 'Wake-up alarm turned off',
                      ),
                      backgroundColor: const Color(0xFF2563EB),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
