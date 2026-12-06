import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/app_version.dart';

/// Lee las versiones publicadas por el CI. No pasa por el cache local: la
/// consulta tiene sentido solo con conexión.
class AppVersionRepository {
  final SupabaseClient _client;

  AppVersionRepository(this._client);

  Future<AppVersion?> fetchLatest() async {
    final row = await _client
        .from('app_versions')
        .select()
        .order('build_number', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : AppVersion.fromSupabase(row);
  }
}
