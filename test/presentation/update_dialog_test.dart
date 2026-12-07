import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_vehiculos/core/theme/app_theme.dart';
import 'package:gestor_vehiculos/data/services/update_download.dart';
import 'package:gestor_vehiculos/data/services/update_installer.dart';
import 'package:gestor_vehiculos/domain/models/app_version.dart';
import 'package:gestor_vehiculos/presentation/providers/app_update_provider.dart';
import 'package:gestor_vehiculos/presentation/widgets/update_dialog.dart';
import 'package:package_info_plus/package_info_plus.dart';

final _artifact = UpdateArtifact(
  url: Uri.parse(
      'https://ref.supabase.co/storage/v1/object/public/releases/android/a.apk'),
  sha256: '0' * 64,
  size: 10,
);

AvailableUpdate _update({bool mandatory = false, String? notes}) {
  return AvailableUpdate(
    version: AppVersion(version: '1.2.0', buildNumber: 5, notes: notes),
    artifact: _artifact,
    mandatory: mandatory,
  );
}

/// Instalador de prueba: cuenta descargas y aperturas, y puede fallar al bajar.
class _FakeInstaller extends UpdateInstaller {
  final bool failDownload;
  int downloads = 0;
  int installs = 0;

  _FakeInstaller({this.failDownload = false})
      : super(UpdateDownload(releasesBase: Uri.parse('https://ref.supabase.co/')));

  @override
  Future<File> download(
    UpdateArtifact artifact, {
    required void Function(double progress) onProgress,
  }) async {
    downloads++;
    if (failDownload) {
      throw const UpdateException('La descarga respondió HTTP 503');
    }
    onProgress(1);
    return File('gestor-vehiculos.apk');
  }

  @override
  Future<void> install(File installer) async => installs++;
}

Future<void> _pumpDialog(
  WidgetTester tester,
  AvailableUpdate update, {
  UpdateInstaller? installer,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        updateInstallerProvider
            .overrideWithValue(installer ?? _FakeInstaller(failDownload: true)),
        packageInfoProvider.overrideWith(
          (ref) async => PackageInfo(
            appName: 'Gestor de Vehículos',
            packageName: 'com.vehiclemanager.gestor_vehiculos',
            version: '1.1.0',
            buildNumber: '4',
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: UpdateDialog(update: update)),
      ),
    ),
  );
}

void main() {
  testWidgets('ofrece la versión con sus notas y se puede postergar',
      (tester) async {
    await _pumpDialog(tester, _update(notes: '- Cargas más rápidas'));

    expect(find.text('¿Actualizar a la versión 1.2.0?'), findsOneWidget);
    expect(find.text('- Cargas más rápidas'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);
    expect(find.text('Actualizar'), findsOneWidget);
  });

  testWidgets('sin notas usa un texto genérico', (tester) async {
    await _pumpDialog(tester, _update());

    expect(find.text('Trae mejoras y correcciones.'), findsOneWidget);
  });

  testWidgets('obligatoria no se puede postergar', (tester) async {
    await _pumpDialog(tester, _update(mandatory: true));

    expect(find.text('Más tarde'), findsNothing);
    expect(
      find.text('Esta versión es necesaria para seguir usando la app.'),
      findsOneWidget,
    );
  });

  testWidgets('si falla ofrece reintentar, el navegador y copiar el detalle',
      (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await _pumpDialog(tester, _update());

    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No se pudo instalar la actualización'),
        findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Abrir en el navegador'), findsOneWidget);

    await tester.tap(find.text('Copiar detalle'));
    await tester.pumpAndSettle();

    expect(find.text('Detalle copiado'), findsOneWidget);
    expect(copied, contains('de 1.1.0+4 a 1.2.0+5'));
    expect(copied, contains('HTTP 503'));
  });

  testWidgets('abierto el instalador, "Instalar" lo reabre sin volver a bajar',
      (tester) async {
    final installer = _FakeInstaller();
    await _pumpDialog(tester, _update(), installer: installer);

    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Confirmá la instalación'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);

    await tester.tap(find.text('Instalar'));
    await tester.pumpAndSettle();

    expect(installer.downloads, 1);
    expect(installer.installs, 2);
  });
}
