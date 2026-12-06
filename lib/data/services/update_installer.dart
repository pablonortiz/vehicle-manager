import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/app_version.dart';
import 'update_download.dart';

/// Descarga una actualización y la entrega al instalador de cada plataforma:
/// el del sistema en Android y el Setup de Inno en Windows.
class UpdateInstaller {
  final UpdateDownload _download;

  UpdateInstaller(this._download);

  /// La plataforma actual, si cada release le publica un instalador.
  static UpdatePlatform? get currentPlatform {
    if (Platform.isAndroid) return UpdatePlatform.android;
    if (Platform.isWindows) return UpdatePlatform.windows;
    return null;
  }

  Future<void> install(
    UpdateArtifact artifact, {
    required void Function(double progress) onProgress,
  }) async {
    final workDir = await _freshWorkDir();
    if (Platform.isAndroid) {
      final apk = File(p.join(workDir.path, 'gestor-vehiculos.apk'));
      await _download.fetch(artifact, apk, onProgress);
      await _openAndroidInstaller(apk);
    } else {
      final setup = File(p.join(workDir.path, 'GestorVehiculos_Setup.exe'));
      await _download.fetch(artifact, setup, onProgress);
      await _runWindowsSetup(setup, workDir);
    }
  }

  /// Carpeta fija que se vacía en cada intento, para no acumular descargas.
  Future<Directory> _freshWorkDir() async {
    final base = Platform.isAndroid
        ? await getTemporaryDirectory()
        : Directory.systemTemp;
    final dir = Directory(p.join(base.path, 'gestor_update'));
    if (await dir.exists()) await dir.delete(recursive: true);
    return dir.create(recursive: true);
  }

  Future<void> _openAndroidInstaller(File apk) async {
    final result = await OpenFilex.open(
      apk.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw UpdateException(
          'No se abrió el instalador: ${result.type.name} ${result.message}');
    }
  }

  /// La app se cierra para que el Setup pueda reemplazar el .exe en uso; el
  /// Setup instala en silencio y la vuelve a abrir.
  Future<Never> _runWindowsSetup(File setup, Directory workDir) async {
    await Process.start(
      setup.path,
      [
        '/VERYSILENT',
        '/SUPPRESSMSGBOXES',
        '/NORESTART',
        '/CLOSEAPPLICATIONS',
        '/LOG=${p.join(workDir.path, 'install.log')}',
      ],
      mode: ProcessStartMode.detached,
    );
    exit(0);
  }
}
