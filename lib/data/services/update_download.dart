import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../../domain/models/app_version.dart';

/// Falla al actualizar, con el detalle técnico para copiarlo y reportarlo.
class UpdateException implements Exception {
  final String detail;

  const UpdateException(this.detail);

  @override
  String toString() => detail;
}

/// Descarga un binario de actualización y solo lo deja en el destino si viene
/// del bucket de releases y coinciden el tamaño y el SHA-256 publicados.
class UpdateDownload {
  final Uri releasesBase;
  final http.Client Function() _clientFactory;

  static const _idleTimeout = Duration(seconds: 30);

  UpdateDownload({
    required this.releasesBase,
    http.Client Function()? clientFactory,
  }) : _clientFactory = clientFactory ?? http.Client.new;

  Future<void> fetch(
    UpdateArtifact artifact,
    File destination,
    void Function(double progress) onProgress,
  ) async {
    _ensureTrusted(artifact.url);
    final partial = File('${destination.path}.part');
    final client = _clientFactory();
    try {
      final response = await client
          .send(http.Request('GET', artifact.url))
          .timeout(_idleTimeout);
      if (response.statusCode != 200) {
        throw UpdateException(
            'La descarga respondió HTTP ${response.statusCode}');
      }
      await _save(response.stream, partial, artifact.size, onProgress);
      await _verify(partial, artifact.sha256);
      await partial.rename(destination.path);
    } finally {
      client.close();
      if (await partial.exists()) await partial.delete();
    }
  }

  void _ensureTrusted(Uri url) {
    final trusted = url.scheme == 'https' &&
        url.host == releasesBase.host &&
        url.path.startsWith(releasesBase.path);
    if (!trusted) throw UpdateException('Origen no autorizado: $url');
  }

  Future<void> _save(
    Stream<List<int>> body,
    File partial,
    int expectedSize,
    void Function(double progress) onProgress,
  ) async {
    final sink = partial.openWrite();
    var received = 0;
    try {
      await for (final chunk in body.timeout(_idleTimeout)) {
        received += chunk.length;
        if (received > expectedSize) {
          throw UpdateException(
              'La descarga supera los $expectedSize bytes publicados');
        }
        sink.add(chunk);
        onProgress(received / expectedSize);
      }
    } finally {
      await sink.close();
    }
    if (received != expectedSize) {
      throw UpdateException('Se descargaron $received de $expectedSize bytes');
    }
  }

  Future<void> _verify(File file, String expectedSha256) async {
    final digest = await sha256.bind(file.openRead()).first;
    if (digest.toString() != expectedSha256) {
      throw const UpdateException('El SHA-256 no coincide con el publicado');
    }
  }
}
