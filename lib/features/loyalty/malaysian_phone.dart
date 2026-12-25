/// Malaysian mobile number in the one stored form: 0 then 9 or 10 digits (for example
/// 0192684698). Accepts 0..., +60... and 60... Returns null when it is not a mobile number.
String? canonicalMalaysianPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('60')) {
    digits = '0${digits.substring(2)}';
  }
  if (!digits.startsWith('0')) {
    digits = '0$digits';
  }
  return RegExp(r'^01[0-9]{8,9}$').hasMatch(digits) ? digits : null;
}
