import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/config/supabase_config.dart';
import '../../data/repositories/app_version_repository.dart';
import '../../data/services/update_download.dart';
import '../../data/services/update_installer.dart';
import '../../domain/models/app_version.dart';

final packageInfoProvider =
    FutureProvider<PackageInfo>((ref) => PackageInfo.fromPlatform());

/// La actualización a ofrecer al abrir la app, o null. Nunca falla: sin
/// conexión o sin Supabase simplemente no hay aviso.
final availableUpdateProvider = FutureProvider<AvailableUpdate?>((ref) async {
  final platform = UpdateInstaller.currentPlatform;
  if (platform == null || !SupabaseConfig.isConfigured) return null;
  try {
    final info = await ref.watch(packageInfoProvider.future);
    final latest =
        await AppVersionRepository(SupabaseConfig.client).fetchLatest();
    return latest?.offerFor(platform, int.tryParse(info.buildNumber) ?? 0);
  } catch (error) {
    debugPrint('No se pudo consultar si hay actualizaciones: $error');
    return null;
  }
});

final updateInstallerProvider = Provider<UpdateInstaller>(
  (ref) => UpdateInstaller(
    UpdateDownload(releasesBase: SupabaseConfig.releasesBucketUrl),
  ),
);
