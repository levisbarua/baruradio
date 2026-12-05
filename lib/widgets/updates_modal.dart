import 'package:flutter/material.dart';
import '../models/station.dart';
import '../services/update_service.dart';

class UpdatesModal extends StatefulWidget {
  final List<RadioStation> currentStations;
  final void Function(List<RadioStation> updatedStations, StationSyncResult result) onStationsUpdated;

  const UpdatesModal({
    super.key,
    required this.currentStations,
    required this.onStationsUpdated,
  });

  @override
  State<UpdatesModal> createState() => _UpdatesModalState();
}

class _UpdatesModalState extends State<UpdatesModal> with WidgetsBindingObserver {
  final UpdateService _updater = UpdateService();
  late List<RadioStation> _stations;
  bool _editingRepo = false;
  late TextEditingController _repoController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _stations = widget.currentStations;
    _repoController = TextEditingController(text: _updater.githubRepo);
    _updater.init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updater.refreshInstallPermissionState();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repoController.dispose();
    super.dispose();
  }

  String _formatSyncTime(String iso) {
    if (iso.isEmpty) return 'Not synced yet';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} $h:$m';
  }

  @override
  Widget build(BuildContext context) {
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
      child: AnimatedBuilder(
        animation: _updater,
        builder: (context, _) {
          final release = _updater.availableUpdate;
          final meta = _updater.catalogMeta;
          final isDownloading = _updater.apkPhase == ApkUpdatePhase.downloading;
          final isCheckingApk = _updater.apkPhase == ApkUpdatePhase.checking;

          return SingleChildScrollView(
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
                        Icons.cloud_sync_rounded,
                        color: Color(0xFF38BDF8),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Online Updates',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Installed ${_updater.installedVersion.displayLabel} • ${_stations.length} stations',
                            style: const TextStyle(
                              color: Color(0xFF9CA3AF),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Station Directory Sync Card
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
                      Row(
                        children: [
                          const Icon(Icons.radio_rounded, color: Color(0xFF38BDF8), size: 18),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Station Directory (Over-the-Air)',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (meta != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB).withAlpha(40),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'v${meta.catalogVersion}',
                                style: const TextStyle(
                                  color: Color(0xFF93C5FD),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _updater.stationStatus,
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
                      ),
                      if (meta != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Last synced: ${_formatSyncTime(meta.syncedAt)}',
                          style: const TextStyle(color: Color(0xFF6B7280), fontSize: 11),
                        ),
                      ],
                      const SizedBox(height: 12),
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
                          onPressed: _updater.isSyncingStations
                              ? null
                              : () async {
                                  final res = await _updater.syncStations(
                                    currentStations: _stations,
                                    onStationsUpdated: (updated, result) {
                                      _stations = updated;
                                      widget.onStationsUpdated(updated, result);
                                    },
                                  );
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    SnackBar(
                                      content: Text(res.message),
                                      backgroundColor: res.success
                                          ? const Color(0xFF2563EB)
                                          : const Color(0xFF334155),
                                    ),
                                  );
                                },
                          icon: _updater.isSyncingStations
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded, size: 18),
                          label: Text(
                            _updater.isSyncingStations ? 'Syncing...' : 'Sync Stations Online',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // App APK Self-Updater Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF000000),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: release != null
                          ? const Color(0xFFFBBF24).withAlpha(110)
                          : Colors.white.withAlpha(24),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.system_update_rounded,
                            color: release != null
                                ? const Color(0xFFFBBF24)
                                : const Color(0xFF38BDF8),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Baruradio App Update (APK)',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (release != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFBBF24).withAlpha(45),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                release.version.displayLabel,
                                style: const TextStyle(
                                  color: Color(0xFFFBBF24),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _updater.apkStatus,
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
                      ),
                      if (release != null && release.releaseNotes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D1117),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            release.releaseNotes,
                            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                          ),
                        ),
                      ],
                      if (isDownloading) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _updater.totalBytes > 0 ? _updater.downloadProgress : null,
                            minHeight: 7,
                            backgroundColor: const Color(0xFF1E293B),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(color: Colors.white.withAlpha(45)),
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: (isCheckingApk || isDownloading)
                                  ? null
                                  : () => _updater.checkForAppUpdate(),
                              icon: isCheckingApk
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(isCheckingApk ? 'Checking...' : 'Check Update'),
                            ),
                          ),
                          if (release != null) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: _updater.apkPhase == ApkUpdatePhase.needsPermission
                                  ? FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(0xFFFBBF24),
                                        foregroundColor: Colors.black,
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                      onPressed: () => _updater.openInstallPermissionSettings(),
                                      icon: const Icon(Icons.security_rounded, size: 18),
                                      label: const Text('Allow Install'),
                                    )
                                  : FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(0xFF2563EB),
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                      onPressed: isDownloading
                                          ? null
                                          : () => _updater.downloadAndInstallUpdate(),
                                      icon: const Icon(Icons.download_rounded, size: 18),
                                      label: Text(isDownloading ? 'Downloading...' : 'Install Now'),
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // GitHub Source Configuration
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF000000),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withAlpha(20)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.code_rounded, color: Color(0xFF9CA3AF), size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'GitHub Source: ${_updater.githubRepo}',
                              style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _editingRepo = !_editingRepo;
                                _repoController.text = _updater.githubRepo;
                              });
                            },
                            child: Text(
                              _editingRepo ? 'Cancel' : 'Change',
                              style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      if (_editingRepo) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _repoController,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: const InputDecoration(
                                  hintText: 'username/baruradio',
                                  hintStyle: TextStyle(color: Color(0xFF6B7280)),
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                              ),
                              onPressed: () async {
                                final ok = await _updater.setGithubRepo(_repoController.text);
                                if (!mounted) return;
                                if (ok) {
                                  setState(() => _editingRepo = false);
                                } else {
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Enter a valid GitHub repo like owner/baruradio'),
                                    ),
                                  );
                                }
                              },
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
