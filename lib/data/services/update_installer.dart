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

  /// Descarga y verifica el instalador de la plataforma actual.
  Future<File> download(
    UpdateArtifact artifact, {
    required void Function(double progress) onProgress,
  }) async {
    final workDir = await _freshWorkDir();
    final name =
        Platform.isAndroid ? 'gestor-vehiculos.apk' : 'GestorVehiculos_Setup.exe';
    final file = File(p.join(workDir.path, name));
    await _download.fetch(artifact, file, onProgress);
    return file;
  }

  /// En Windows la app se cierra y no vuelve de esta llamada. En Android el
  /// instalador del sistema queda encima y se puede volver a abrir con el
  /// mismo archivo si el usuario lo cerró.
  Future<void> install(File installer) => Platform.isAndroid
      ? _openAndroidInstaller(installer)
      : _runWindowsSetup(installer);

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
  Future<Never> _runWindowsSetup(File setup) async {
    await Process.start(
      setup.path,
      [
        '/VERYSILENT',
        '/SUPPRESSMSGBOXES',
        '/NORESTART',
        '/CLOSEAPPLICATIONS',
        '/LOG=${p.join(setup.parent.path, 'install.log')}',
      ],
      mode: ProcessStartMode.detached,
    );
    exit(0);
  }
}
