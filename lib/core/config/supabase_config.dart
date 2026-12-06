import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static String get supabaseUrl => dotenv.env['SUPABASE_URL'] ?? '';
  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY'] ?? '';

  static SupabaseClient get client => Supabase.instance.client;

  /// Bucket público donde el CI sube el APK y el instalador de Windows.
  static Uri get releasesBucketUrl =>
      Uri.parse('$supabaseUrl/storage/v1/object/public/releases/');

  static Future<void> initialize() async {
    if (!isConfigured) return;
    
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
  }

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && 
      supabaseAnonKey.isNotEmpty &&
      supabaseUrl != 'TU_SUPABASE_URL' &&
      !supabaseUrl.startsWith('https://tu-');
}
