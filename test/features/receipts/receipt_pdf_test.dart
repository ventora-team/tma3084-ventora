import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/receipts/receipt_data.dart';
import 'package:mawar_cake_house/features/receipts/receipt_pdf.dart';

void main() {
  test('receipt is a PDF document', () async {
    final bytes = await buildReceiptPdf(
      ReceiptData(
        orderNumber: 'MCH-2026-12-0001',
        customerName: 'Aminah',
        customerPhone: '0192684698',
        pickupAt: DateTime(2026, 12, 25, 19, 5),
        channel: 'walk_in',
        lines: [
          ReceiptLine(
            name: 'Cake',
            size: 'Medium',
            quantity: 2,
            unitPriceSen: 6600,
          ),
        ],
        subtotalSen: 13200,
        voucherCode: '',
        voucherDiscountSen: 0,
        sstRate: 6,
        sstSen: 792,
        grandTotalSen: 13992,
        pointsUsed: 0,
        pointsEarned: 40,
        payments: [
          ReceiptPayment(
            stage: 'deposit',
            amountSen: 13992,
            method: 'cash',
            status: 'confirmed',
          ),
        ],
      ),
    );
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
