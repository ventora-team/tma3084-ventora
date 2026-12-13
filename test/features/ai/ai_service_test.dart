import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/ai/data/ai_service.dart';

void main() {
  group('stripFinancialNumbers', () {
    test('redacts MYR, RM, and dollar amounts', () {
      expect(
        stripFinancialNumbers('Total is MYR 120.50 or \$35 and RM40'),
        'Total is [amount] or [amount] and [amount]',
      );
    });

    test('redacts numbers following payment keywords', () {
      expect(
        stripFinancialNumbers('Refund 45, price: 80, total 150, payment 30%'),
        'Refund [amount], price: [amount], total [amount], payment [amount]',
      );
    });

    test('preserves cake sizes, quantities, dates, and pickup times', () {
      const msg =
          'Can I order 3 boxes of cupcakes, 8 inch pandan on 14 Dec at 4pm?';
      expect(stripFinancialNumbers(msg), msg);
    });
  });

  group('looksLikeComplaint', () {
    test('detects English and Malay complaint keywords regardless of case', () {
      for (final msg in [
        'RUDE staff at counter',
        'Terrible frosting',
        'Aduan kek basi',
        'Kek lambat sampai, sangat kecewa dan teruk',
        'Order salah saiz',
      ]) {
        expect(looksLikeComplaint(msg), isTrue, reason: msg);
      }
    });

    test('ignores normal customer inquiries', () {
      for (final msg in [
        'Hi, ada kek coklat hari ini?',
        'Are your cakes halal?',
        'Can I change my pickup time to 5pm?',
      ]) {
        expect(looksLikeComplaint(msg), isFalse, reason: msg);
      }
    });
  });

  group('AiUnavailable and templates', () {
    test('exposes reason and specific user-facing message', () {
      const limit = AiUnavailable('daily_limit');
      const net = AiUnavailable('network');
      const status = AiUnavailable('status 502');

      expect(limit.reason, 'daily_limit');
      expect(
        limit.message,
        "Today's 100 AI drafts are used up. Use a template reply.",
      );
      expect(net.message, 'AI is unavailable. Use a template reply.');
      expect(status.message, 'AI is unavailable. Use a template reply.');
    });

    test('provides three non-empty canned template replies', () {
      expect(templateReplies, hasLength(3));
      for (final reply in templateReplies) {
        expect(reply.trim(), isNotEmpty);
      }
    });
  });
}
