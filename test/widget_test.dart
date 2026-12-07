import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:radio_app/models/station.dart';
import 'package:radio_app/services/played_tracks_service.dart';
import 'package:radio_app/services/recording_service.dart';
import 'package:radio_app/services/station_service.dart';
import 'package:radio_app/services/update_service.dart';
import 'package:radio_app/widgets/download_audio_modal.dart';
import 'package:radio_app/widgets/played_tracks_modal.dart';
import 'package:radio_app/widgets/station_logo.dart';
import 'package:radio_app/widgets/updates_modal.dart';
import 'package:radio_app/widgets/visualizer_bars.dart';

void main() {
  group('StationService curated directory', () {
    test('curatedStations has unique ids, valid URLs, and bundled asset logos', () {
      final ids = <String>{};
      expect(StationService.curatedStations.length, greaterThanOrEqualTo(40));
      for (final station in StationService.curatedStations) {
        expect(ids.add(station.id), isTrue, reason: 'Duplicate id: ${station.id}');
        expect(station.name.trim(), isNotEmpty);
        expect(
          station.streamUrl.startsWith('http://') || station.streamUrl.startsWith('https://'),
          isTrue,
          reason: 'Invalid streamUrl for ${station.id}',
        );
        expect(
          station.assetLogo.startsWith('assets/logos/'),
          isTrue,
          reason: 'Missing bundled assetLogo for ${station.id}',
        );
      }
    });

    test('findStationById resolves curated and extra stations', () {
      final found = StationService.findStationById('ke-classic-105');
      expect(found, isNotNull);
      expect(found!.name, 'Classic 105 FM');
      expect(StationService.findStationById('non-existent-id'), isNull);
    });
  });

  group('RadioStation model', () {
    test('fromRadioBrowser sanitizes null and svg favicons', () {
      final s1 = RadioStation.fromRadioBrowser({
        'stationuuid': '123',
        'name': 'Test Station',
        'tags': 'pop,news,talk',
        'country': 'Kenya',
        'bitrate': 128,
        'url_resolved': 'https://example.com/live.mp3',
        'favicon': 'null',
      });
      expect(s1.favicon, isEmpty);
      expect(s1.genre, 'pop / news');
      expect(s1.bitrate, '128 kbps');

      final s2 = RadioStation.fromRadioBrowser({
        'stationuuid': '456',
        'name': 'SVG Station',
        'url': 'https://example.com/stream',
        'favicon': 'https://example.com/logo.svg',
      });
      expect(s2.favicon, isEmpty);
    });

    test('toJson and fromJson round-trip preserves assetLogo', () {
      const original = RadioStation(
        id: 'ke-test',
        name: 'Baruradio Test',
        genre: 'Pop',
        country: 'Kenya',
        bitrate: '128 kbps',
        streamUrl: 'https://example.com/stream.mp3',
        assetLogo: 'assets/logos/ke-classic-105.png',
      );
      final restored = RadioStation.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.assetLogo, original.assetLogo);
    });
  });

  test('RecordedClip.formattedSize formats bytes, KB, and MB cleanly', () {
    final now = DateTime(2026, 12, 2);
    final b = RecordedClip(file: File('a.mp3'), displayName: 'A', sizeBytes: 512, modifiedAt: now);
    final kb = RecordedClip(file: File('b.mp3'), displayName: 'B', sizeBytes: 2048, modifiedAt: now);
    final mb = RecordedClip(file: File('c.mp3'), displayName: 'C', sizeBytes: 2 * 1024 * 1024, modifiedAt: now);
    expect(b.formattedSize, '512 B');
    expect(kb.formattedSize, '2.0 KB');
    expect(mb.formattedSize, '2.00 MB');
  });

  testWidgets('StationLogo renders uniform broadcast badge for worldwide station without favicon',
      (WidgetTester tester) async {
    const worldwideStation = RadioStation(
      id: 'rb-999',
      name: 'Nairobi 99.9 FM',
      genre: 'Urban',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://example.com/live.mp3',
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: StationLogo(station: worldwideStation, size: 72),
          ),
        ),
      ),
    );
    expect(find.text('FM'), findsOneWidget);
    expect(find.text('99.9'), findsOneWidget);
    expect(find.text('NAIROBI 99.9 FM'), findsOneWidget);
  });

  testWidgets('VisualizerBars builds in idle and playing states without error',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: VisualizerBars(isPlaying: true, barCount: 10),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(VisualizerBars), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: VisualizerBars(isPlaying: false, barCount: 10),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(VisualizerBars), findsOneWidget);
  });

  group('Online updates and catalog merging', () {
    test('mergeCatalogStations updates existing stations, preserves assetLogo, and places new Kenyan stations first', () {
      const base = [
        RadioStation(
          id: 'ke-1',
          name: 'Kenya One',
          genre: 'Pop',
          country: 'Kenya',
          bitrate: '128 kbps',
          streamUrl: 'https://old.example.com/1',
          assetLogo: 'assets/logos/ke-1.png',
        ),
        RadioStation(
          id: 'intl-1',
          name: 'World One',
          genre: 'Jazz',
          country: 'United States',
          bitrate: '128 kbps',
          streamUrl: 'https://world.example.com/1',
          assetLogo: 'assets/logos/intl-1.png',
        ),
      ];
      const remote = [
        RadioStation(
          id: 'ke-1',
          name: 'Kenya One HD',
          genre: 'Pop',
          country: 'Kenya',
          bitrate: '192 kbps',
          streamUrl: 'https://new.example.com/1',
        ),
        RadioStation(
          id: 'ke-new',
          name: 'Nairobi Fresh FM',
          genre: 'Urban',
          country: 'Kenya',
          bitrate: '128 kbps',
          streamUrl: 'https://fresh.example.com/live',
        ),
      ];

      final merged = StationService.mergeCatalogStations(base, remote, deletedIds: const ['intl-1']);
      expect(merged.length, 2);
      expect(merged[0].id, 'ke-1');
      expect(merged[0].streamUrl, 'https://new.example.com/1');
      expect(merged[0].assetLogo, 'assets/logos/ke-1.png');
      expect(merged[1].id, 'ke-new');
    });

    test('AppVersionInfo comparison and GitHub feed parsing handle releases accurately', () {
      const installed = AppVersionInfo(versionName: '1.1.0', versionCode: 2);
      expect(const AppVersionInfo(versionName: '1.2.0', versionCode: 0).isNewerThan(installed), isTrue);
      expect(const AppVersionInfo(versionName: '1.1.0', versionCode: 3).isNewerThan(installed), isTrue);
      expect(const AppVersionInfo(versionName: '1.1.0', versionCode: 2).isNewerThan(installed), isFalse);

      final manifest = UpdateService.parseVersionManifest({
        'versionName': '1.2.0',
        'versionCode': 3,
        'apkUrl': 'https://github.com/levisbarua/baruradio/releases/download/v1.2.0/Baruradio.apk',
        'releaseNotes': 'New stations added',
      });
      expect(manifest, isNotNull);
      expect(manifest!.version.isNewerThan(installed), isTrue);

      final release = UpdateService.parseGithubRelease({
        'tag_name': 'v1.2.1+4',
        'body': 'Hotfix release',
        'assets': [
          {
            'name': 'Baruradio-v1.2.1.apk',
            'browser_download_url': 'https://github.com/levisbarua/baruradio/releases/download/v1.2.1/Baruradio-v1.2.1.apk',
          }
        ],
      });
      expect(release, isNotNull);
      expect(release!.version.versionName, '1.2.1');
      expect(release.version.versionCode, 4);
      expect(UpdateService.normalizeRepoSlug('https://github.com/levisbarua/baruradio.git'), 'levisbarua/baruradio');
    });

    test('generated updates/stations.json and updates/version.json parse cleanly', () {
      final stationsFile = File('updates/stations.json');
      final versionFile = File('updates/version.json');
      expect(stationsFile.existsSync(), isTrue);
      expect(versionFile.existsSync(), isTrue);

      final stationsJson = jsonDecode(stationsFile.readAsStringSync()) as Map<String, dynamic>;
      final parsedStations = (stationsJson['stations'] as List)
          .map((e) => RadioStation.fromJson(e as Map<String, dynamic>))
          .where((s) => s.id.isNotEmpty && s.streamUrl.isNotEmpty)
          .toList();
      expect(parsedStations.length, greaterThanOrEqualTo(StationService.curatedStations.length));

      final versionJson = jsonDecode(versionFile.readAsStringSync()) as Map<String, dynamic>;
      final manifest = UpdateService.parseVersionManifest(versionJson);
      expect(manifest, isNotNull);
      expect(manifest!.version.versionName, '1.1.4');
      expect(manifest.version.versionCode, 6);
      expect(manifest.apkUrl, startsWith('https://github.com/levisbarua/baruradio/'));
    });

    test('RecordingService.stopRecording handles concurrent idle calls safely', () async {
      final recorder = RecordingService();
      final results = await Future.wait([
        recorder.stopRecording(),
        recorder.stopRecording(),
      ]);
      expect(results, [null, null]);
    });

    testWidgets('UpdatesModal builds and handles app resume lifecycle safely',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UpdatesModal(
              currentStations: StationService.curatedStations,
              onStationsUpdated: (_, _) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Online Updates'), findsOneWidget);
      expect(find.textContaining('GitHub Source'), findsNothing);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Sync Stations Online'), findsOneWidget);
    });
  });

  group('Music Played and Download Audio', () {
    test('PlayedTracksService logs meaningful tracks and avoids back-to-back duplicates', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final service = PlayedTracksService();
      await service.clearHistory();
      final station = StationService.curatedStations.first;

      expect(await service.recordTrack(title: 'live', station: station), isFalse);
      expect(await service.recordTrack(title: 'Sauti Sol - Suzanna', station: station), isTrue);
      expect(await service.recordTrack(title: 'Sauti Sol - Suzanna', station: station), isFalse);

      expect(service.tracks.length, 1);
      expect(service.tracks.first.displayArtist, 'Sauti Sol');
      expect(service.tracks.first.displayTrack, 'Suzanna');
    });

    test('RecordingService.inferAudioExtension resolves extensions from headers and URLs', () {
      expect(RecordingService.inferAudioExtension('https://x.com/a', 'audio/mpeg'), 'mp3');
      expect(RecordingService.inferAudioExtension('https://x.com/track.m4a'), 'm4a');
      expect(RecordingService.inferAudioExtension('https://x.com/clip.ogg'), 'ogg');
      expect(RecordingService.inferAudioExtension('https://x.com/audio', 'audio/aac'), 'aac');
    });

    testWidgets('PlayedTracksModal and DownloadAudioModal build cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayedTracksModal(
              availableStations: StationService.curatedStations,
              onPlayStation: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Music Played'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DownloadAudioModal(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Download Audio'), findsWidgets);
    });
  });
}
