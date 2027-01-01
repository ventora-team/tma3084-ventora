import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Uploads product photos to the public `menu-photos` bucket.
class MenuPhotoStore {
  MenuPhotoStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _bucket = 'menu-photos';

  /// Uploads the bytes and returns the file name to store in products.photo_url.
  Future<String> upload({
    required Uint8List bytes,
    required String extension,
  }) async {
    final ext = extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final safeExt = ext.isEmpty ? 'jpg' : ext;
    final name = 'product-${DateTime.now().millisecondsSinceEpoch}.$safeExt';
    await _supabase.storage
        .from(_bucket)
        .uploadBinary(
          name,
          bytes,
          fileOptions: FileOptions(contentType: _contentType(safeExt)),
        );
    return name;
  }

  static String _contentType(String ext) => switch (ext) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };
}
