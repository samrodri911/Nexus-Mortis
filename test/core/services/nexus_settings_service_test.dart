import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/services/settings_storage_io.dart';

void main() {
  group('NexusSettingsService', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('nexus_settings_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('serializa escrituras concurrentes y persiste atómicamente en JSON', () async {
      final service = NexusSettingsService.forTest(
        storage: FileSettingsStorage(directoryProvider: () async => tempDir),
      );

      final futures = <Future<void>>[];
      for (int i = 1; i <= 15; i++) {
        futures.add(
          service.update(
            NexusSettings(
              sfxEnabled: i.isOdd,
              sfxVolume: (i / 15.0).clamp(0.05, 1.0),
              bgmEnabled: i % 3 == 0,
              bgmVolume: 0.42,
              hapticsEnabled: i.isEven,
              highlightClueKeywords: i == 15,
            ),
          ),
        );
      }
      await Future.wait(futures);
      await service.flushWrites();

      final targetFile = File('${tempDir.path}/nexus_mortis_settings.json');
      final tmpFile = File('${tempDir.path}/nexus_mortis_settings.json.tmp');
      expect(await targetFile.exists(), isTrue);
      expect(await tmpFile.exists(), isFalse);

      final readerService = NexusSettingsService.forTest(
        storage: FileSettingsStorage(directoryProvider: () async => tempDir),
      );
      await readerService.initialize();

      expect(readerService.current.sfxEnabled, isTrue);
      expect(readerService.current.sfxVolume, closeTo(1.0, 0.001));
      expect(readerService.current.bgmEnabled, isTrue);
      expect(readerService.current.bgmVolume, closeTo(0.42, 0.001));
      expect(readerService.current.hapticsEnabled, isFalse);
      expect(readerService.current.highlightClueKeywords, isTrue);
    });

    test('updateInMemory actualiza el notifier sin escribir a disco hasta persistCurrent', () async {
      final service = NexusSettingsService.forTest(
        storage: FileSettingsStorage(directoryProvider: () async => tempDir),
      );
      final targetFile = File('${tempDir.path}/nexus_mortis_settings.json');

      service.updateInMemory(const NexusSettings(bgmVolume: 0.77, sfxEnabled: false));
      expect(service.current.bgmVolume, closeTo(0.77, 0.001));
      expect(await targetFile.exists(), isFalse);

      await service.persistCurrent();
      expect(await targetFile.exists(), isTrue);

      final readerService = NexusSettingsService.forTest(
        storage: FileSettingsStorage(directoryProvider: () async => tempDir),
      );
      await readerService.initialize();
      expect(readerService.current.bgmVolume, closeTo(0.77, 0.001));
      expect(readerService.current.sfxEnabled, isFalse);
    });

    test('persiste reducedMotion, hasCompletedOnboarding y replayOnboardingRequested con retrocompatibilidad JSON', () async {
      final legacyFile = File('${tempDir.path}/nexus_mortis_settings.json');
      await legacyFile.writeAsString(
        '{"sfxEnabled":false,"sfxVolume":0.5,"bgmEnabled":true,"bgmVolume":0.25,"hapticsEnabled":false,"highlightClueKeywords":false}',
      );

      final legacyReader = NexusSettingsService.forTest(
        storage: FileSettingsStorage(directoryProvider: () async => tempDir),
      );
      await legacyReader.initialize();
      expect(legacyReader.current.sfxEnabled, isFalse);
      expect(legacyReader.current.reducedMotion, isFalse);
      expect(legacyReader.current.hasCompletedOnboarding, isFalse);
      expect(legacyReader.current.replayOnboardingRequested, isFalse);

      await legacyReader.update(
        legacyReader.current.copyWith(
          reducedMotion: true,
          hasCompletedOnboarding: true,
          replayOnboardingRequested: true,
        ),
      );

      final modernReader = NexusSettingsService.forTest(
        storage: FileSettingsStorage(directoryProvider: () async => tempDir),
      );
      await modernReader.initialize();
      expect(modernReader.current.reducedMotion, isTrue);
      expect(modernReader.current.hasCompletedOnboarding, isTrue);
      expect(modernReader.current.replayOnboardingRequested, isTrue);
    });
  });
}
