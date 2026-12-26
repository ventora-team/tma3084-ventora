import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:mawar_cake_house/features/receipts/receipt_data.dart';
import 'package:mawar_cake_house/features/receipts/receipt_pdf.dart';

ReceiptData _full() => ReceiptData(
  orderNumber: 'MCH-2026-12-0001',
  customerName: 'Aina',
  customerPhone: '0123456789',
  pickupAt: DateTime(2026, 12, 28, 14, 5),
  channel: 'walk_in',
  lines: [
    ReceiptLine(
      name: 'Chocolate',
      size: '6 inch',
      quantity: 2,
      unitPriceSen: 4500,
    ),
  ],
  subtotalSen: 9000,
  voucherCode: 'SAVE10',
  voucherDiscountSen: 900,
  sstRate: 6,
  sstSen: 486,
  grandTotalSen: 8586,
  pointsUsed: 100,
  pointsEarned: 20,
  payments: [
    ReceiptPayment(
      stage: 'deposit',
      amountSen: 2576,
      method: 'cash',
      status: 'confirmed',
    ),
  ],
);

ReceiptData _minimal() => ReceiptData(
  orderNumber: 'MCH-2026-12-0002',
  customerName: '',
  customerPhone: '',
  pickupAt: DateTime(2026, 12, 29, 9, 0),
  channel: 'pickup',
  lines: const [],
  subtotalSen: 0,
  voucherCode: '',
  voucherDiscountSen: 0,
  sstRate: 0,
  sstSen: 0,
  grandTotalSen: 0,
  pointsUsed: 0,
  pointsEarned: 0,
  payments: const [],
);

void main() {
  group('ReceiptLine', () {
    test('line total is quantity times unit price in sen', () {
      final line = ReceiptLine(
        name: 'Chocolate',
        size: '6 inch',
        quantity: 3,
        unitPriceSen: 4500,
      );
      expect(line.lineTotalSen, 13500);
    });
  });

  group('buildReceiptPdf', () {
    test(
      'builds a PDF when voucher, points and payments are present',
      () async {
        final bytes = await buildReceiptPdf(_full());
        expect(bytes, isA<Uint8List>());
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        expect(bytes.length, greaterThan(500));
      },
    );

    test(
      'builds a PDF with no customer, voucher, points or payments',
      () async {
        final bytes = await buildReceiptPdf(_minimal());
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      },
    );

    test('builds a PDF with a voucher but no points', () async {
      final r = _full();
      final bytes = await buildReceiptPdf(
        ReceiptData(
          orderNumber: r.orderNumber,
          customerName: r.customerName,
          customerPhone: '',
          pickupAt: r.pickupAt,
          channel: r.channel,
          lines: r.lines,
          subtotalSen: r.subtotalSen,
          voucherCode: r.voucherCode,
          voucherDiscountSen: r.voucherDiscountSen,
          sstRate: r.sstRate,
          sstSen: r.sstSen,
          grandTotalSen: r.grandTotalSen,
          pointsUsed: 0,
          pointsEarned: 0,
          payments: r.payments,
        ),
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
