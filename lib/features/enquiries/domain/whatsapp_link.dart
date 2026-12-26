import 'package:url_launcher/url_launcher.dart';

/// Extracts Malaysian phone digits for `wa.me/<digits>` (e.g. `012-345 6789` -> `60123456789`).
String? whatsappPhoneDigits(String? phone) {
  if (phone == null) return null;
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length < 8) return null;
  if (digits.startsWith('60')) return digits;
  if (digits.startsWith('0')) return '60${digits.substring(1)}';
  return '60$digits';
}

/// Builds a `https://wa.me/...` link with optional recipient phone and prefilled text.
Uri buildWhatsAppUri({String? phone, String? text}) {
  final digits = whatsappPhoneDigits(phone);
  final path = digits == null ? '/' : '/$digits';
  final cleaned = text?.trim();
  return Uri.https(
    'wa.me',
    path,
    cleaned != null && cleaned.isNotEmpty ? {'text': cleaned} : null,
  );
}

/// Opens [uri] in an external browser or WhatsApp app. Returns false if launching fails.
Future<bool> openExternalUri(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
