import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// The shop-wide halal logo (FR-06, FR-08). Stored in the public
/// `shop-assets` bucket; its file name is kept in `shop_settings`.
class ShopLogoStore {
  ShopLogoStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _bucket = 'shop-assets';
  static const _settingKey = 'halal_logo_path';
  static const _timeout = Duration(seconds: 30);

  /// Public URL of the halal logo, or null if none has been uploaded yet.
  Future<String?> fetchHalalLogoUrl() async {
    final rows = await _supabase
        .from('shop_settings')
        .select('value')
        .eq('key', _settingKey)
        .timeout(const Duration(seconds: 15));
    if (rows.isEmpty) return null;
    final path = rows.first['value'] as String;
    return _supabase.storage.from(_bucket).getPublicUrl(path);
  }

  /// Uploads a PNG or JPEG and makes it the logo shown on the QR menu.
  /// Each upload gets a new file name, so customers never see an old copy.
  Future<void> uploadHalalLogo({
    required Uint8List bytes,
    required String extension,
  }) async {
    final ext = extension.toLowerCase() == 'png' ? 'png' : 'jpg';
    final contentType = ext == 'png' ? 'image/png' : 'image/jpeg';
    final path =
        'halal-logo-${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _supabase.storage
        .from(_bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        )
        .timeout(_timeout);

    await _supabase
        .from('shop_settings')
        .upsert({
          'key': _settingKey,
          'value': path,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
          'updated_by': _supabase.auth.currentUser?.id,
        })
        .timeout(const Duration(seconds: 15));
  }
}
