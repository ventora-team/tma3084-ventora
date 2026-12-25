import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/loyalty/malaysian_phone.dart';

void main() {
  test('0, +60 and 60 forms give the same stored number', () {
    expect(canonicalMalaysianPhone('0192684698'), '0192684698');
    expect(canonicalMalaysianPhone('+60192684698'), '0192684698');
    expect(canonicalMalaysianPhone('60 19-268 4698'), '0192684698');
  });

  test('numbers that are not Malaysian mobiles are rejected', () {
    expect(canonicalMalaysianPhone(''), isNull);
    expect(canonicalMalaysianPhone('0312345678'), isNull);
    expect(canonicalMalaysianPhone('+6019268'), isNull);
  });
}
