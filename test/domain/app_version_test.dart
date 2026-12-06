import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_vehiculos/domain/models/app_version.dart';

const _hash = 'ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789';

Map<String, dynamic> _row({
  int buildNumber = 5,
  int? minBuildNumber,
  bool withApk = true,
  bool withSetup = true,
}) {
  return {
    'id': '7c1e2d3f-0000-4000-8000-000000000000',
    'version': '1.2.0',
    'build_number': buildNumber,
    'notes': '- Cargas más rápidas',
    'apk_url': withApk
        ? 'https://ref.supabase.co/storage/v1/object/public/releases/android/gestor-vehiculos-1.2.0-b5.apk'
        : null,
    'apk_sha256': withApk ? _hash : null,
    'apk_size': withApk ? 38000000 : null,
    'setup_url': withSetup
        ? 'https://ref.supabase.co/storage/v1/object/public/releases/windows/GestorVehiculos_Setup-1.2.0-b5.exe'
        : null,
    'setup_sha256': withSetup ? _hash : null,
    'setup_size': withSetup ? 21000000 : null,
    'min_build_number': minBuildNumber,
    'created_at': '2026-12-05T23:00:00+00:00',
  };
}

void main() {
  group('AppVersion.fromSupabase', () {
    test('lee la fila con los dos instaladores', () {
      final version = AppVersion.fromSupabase(_row());

      expect(version.version, '1.2.0');
      expect(version.buildNumber, 5);
      expect(version.notes, '- Cargas más rápidas');
      expect(version.android!.url.path, endsWith('gestor-vehiculos-1.2.0-b5.apk'));
      expect(version.android!.size, 38000000);
      expect(version.windows!.size, 21000000);
    });

    test('normaliza el hash a minúsculas', () {
      final version = AppVersion.fromSupabase(_row());

      expect(version.android!.sha256, _hash.toLowerCase());
    });

    test('sin hash o tamaño, la plataforma queda sin instalador', () {
      final row = _row()..['apk_sha256'] = null;
      final version = AppVersion.fromSupabase(row);

      expect(version.android, isNull);
      expect(version.windows, isNotNull);
    });
  });

  group('AppVersion.offerFor', () {
    test('ofrece una build más nueva que la instalada', () {
      final offer = AppVersion.fromSupabase(_row(buildNumber: 5))
          .offerFor(UpdatePlatform.android, 4);

      expect(offer, isNotNull);
      expect(offer!.artifact.url.path, endsWith('.apk'));
      expect(offer.mandatory, isFalse);
    });

    test('no ofrece nada si la build instalada es la misma o más nueva', () {
      final version = AppVersion.fromSupabase(_row(buildNumber: 5));

      expect(version.offerFor(UpdatePlatform.android, 5), isNull);
      expect(version.offerFor(UpdatePlatform.android, 6), isNull);
    });

    test('no ofrece nada si la versión no trae instalador para la plataforma',
        () {
      final version = AppVersion.fromSupabase(_row(withSetup: false));

      expect(version.offerFor(UpdatePlatform.windows, 1), isNull);
      expect(version.offerFor(UpdatePlatform.android, 1), isNotNull);
    });

    test('es obligatoria si la build instalada está debajo del mínimo', () {
      final version =
          AppVersion.fromSupabase(_row(buildNumber: 5, minBuildNumber: 4));

      expect(version.offerFor(UpdatePlatform.windows, 3)!.mandatory, isTrue);
      expect(version.offerFor(UpdatePlatform.windows, 4)!.mandatory, isFalse);
    });
  });
}
