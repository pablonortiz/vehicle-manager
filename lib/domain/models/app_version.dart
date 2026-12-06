/// Plataformas con instalador propio en cada release.
enum UpdatePlatform { android, windows }

/// Un binario publicado: la descarga solo vale si coinciden tamaño y SHA-256.
class UpdateArtifact {
  final Uri url;
  final String sha256;
  final int size;

  const UpdateArtifact({
    required this.url,
    required this.sha256,
    required this.size,
  });

  /// null si la fila no trae los tres datos: sin hash no se instala nada.
  static UpdateArtifact? fromColumns(Object? url, Object? sha256, Object? size) {
    if (url is! String || sha256 is! String || size is! int) return null;
    return UpdateArtifact(
      url: Uri.parse(url),
      sha256: sha256.toLowerCase(),
      size: size,
    );
  }
}

/// Una versión publicada (fila de `app_versions`). El CI registra una por
/// release y la app la compara contra la build instalada.
class AppVersion {
  final String version;
  final int buildNumber;
  final String? notes;
  final int? minBuildNumber;
  final UpdateArtifact? android;
  final UpdateArtifact? windows;

  const AppVersion({
    required this.version,
    required this.buildNumber,
    this.notes,
    this.minBuildNumber,
    this.android,
    this.windows,
  });

  factory AppVersion.fromSupabase(Map<String, dynamic> row) {
    return AppVersion(
      version: row['version'] as String,
      buildNumber: row['build_number'] as int,
      notes: row['notes'] as String?,
      minBuildNumber: row['min_build_number'] as int?,
      android: UpdateArtifact.fromColumns(
        row['apk_url'],
        row['apk_sha256'],
        row['apk_size'],
      ),
      windows: UpdateArtifact.fromColumns(
        row['setup_url'],
        row['setup_sha256'],
        row['setup_size'],
      ),
    );
  }

  UpdateArtifact? artifactFor(UpdatePlatform platform) => switch (platform) {
        UpdatePlatform.android => android,
        UpdatePlatform.windows => windows,
      };

  /// La actualización que corresponde ofrecer, o null si la build instalada
  /// ya está al día o esta versión no trae instalador para la plataforma.
  AvailableUpdate? offerFor(UpdatePlatform platform, int installedBuild) {
    final artifact = artifactFor(platform);
    if (artifact == null || buildNumber <= installedBuild) return null;
    final minimum = minBuildNumber;
    return AvailableUpdate(
      version: this,
      artifact: artifact,
      mandatory: minimum != null && installedBuild < minimum,
    );
  }
}

/// Lo que se le ofrece al usuario: qué versión, qué binario y si puede
/// postergarla.
class AvailableUpdate {
  final AppVersion version;
  final UpdateArtifact artifact;
  final bool mandatory;

  const AvailableUpdate({
    required this.version,
    required this.artifact,
    required this.mandatory,
  });
}
