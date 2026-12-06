import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_vehiculos/data/services/update_download.dart';
import 'package:gestor_vehiculos/domain/models/app_version.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _releasesBase =
    Uri.parse('https://ref.supabase.co/storage/v1/object/public/releases/');
final _apkUrl = _releasesBase.resolve('android/gestor-vehiculos-1.2.0-b5.apk');
final _apkBytes = utf8.encode('contenido del apk de prueba');

UpdateArtifact _artifact({Uri? url, String? sha256Hex, int? size}) {
  return UpdateArtifact(
    url: url ?? _apkUrl,
    sha256: sha256Hex ?? sha256.convert(_apkBytes).toString(),
    size: size ?? _apkBytes.length,
  );
}

UpdateDownload _downloadServing(List<int> body, {int status = 200}) {
  return UpdateDownload(
    releasesBase: _releasesBase,
    clientFactory: () => MockClient((_) async => http.Response.bytes(body, status)),
  );
}

void main() {
  late Directory workDir;
  late File destination;

  setUp(() async {
    workDir = await Directory.systemTemp.createTemp('update_download_test_');
    destination = File('${workDir.path}/gestor-vehiculos.apk');
  });

  tearDown(() => workDir.delete(recursive: true));

  test('deja el archivo cuando el tamaño y el SHA-256 coinciden', () async {
    final progress = <double>[];

    await _downloadServing(_apkBytes)
        .fetch(_artifact(), destination, progress.add);

    expect(await destination.readAsBytes(), _apkBytes);
    expect(progress.last, 1.0);
  });

  test('rechaza un SHA-256 distinto y no deja nada en disco', () async {
    final tampered = _artifact(sha256Hex: '0' * 64);

    await expectLater(
      _downloadServing(_apkBytes).fetch(tampered, destination, (_) {}),
      throwsA(isA<UpdateException>()),
    );
    expect(workDir.listSync(), isEmpty);
  });

  test('rechaza una descarga más corta que el tamaño publicado', () async {
    final larger = _artifact(size: _apkBytes.length + 10);

    await expectLater(
      _downloadServing(_apkBytes).fetch(larger, destination, (_) {}),
      throwsA(isA<UpdateException>()),
    );
    expect(workDir.listSync(), isEmpty);
  });

  test('rechaza una descarga más larga que el tamaño publicado', () async {
    final smaller = _artifact(size: _apkBytes.length - 1);

    await expectLater(
      _downloadServing(_apkBytes).fetch(smaller, destination, (_) {}),
      throwsA(isA<UpdateException>()),
    );
    expect(workDir.listSync(), isEmpty);
  });

  test('rechaza una respuesta que no es 200', () async {
    await expectLater(
      _downloadServing(const [], status: 404)
          .fetch(_artifact(), destination, (_) {}),
      throwsA(isA<UpdateException>()),
    );
  });

  test('no descarga desde fuera del bucket de releases', () async {
    var requested = false;
    final download = UpdateDownload(
      releasesBase: _releasesBase,
      clientFactory: () => MockClient((_) async {
        requested = true;
        return http.Response.bytes(_apkBytes, 200);
      }),
    );
    final foreignUrls = [
      Uri.parse('https://otro.supabase.co/storage/v1/object/public/releases/a.apk'),
      Uri.parse('https://ref.supabase.co/storage/v1/object/public/otro/a.apk'),
      Uri.parse('http://ref.supabase.co/storage/v1/object/public/releases/a.apk'),
    ];

    for (final url in foreignUrls) {
      await expectLater(
        download.fetch(_artifact(url: url), destination, (_) {}),
        throwsA(isA<UpdateException>()),
      );
    }
    expect(requested, isFalse);
  });
}
