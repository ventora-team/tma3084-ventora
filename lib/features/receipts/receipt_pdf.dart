import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../orders/domain/money.dart';
import 'receipt_data.dart';

const kBusinessName = 'Mawar Cake House';

/// Builds the receipt as a PDF (SRS FR-15). English. No order status.
Future<Uint8List> buildReceiptPdf(ReceiptData r) async {
  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(24),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            kBusinessName,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text('Receipt ${r.orderNumber}'),
          pw.Text(
            'Customer: ${r.customerName.isEmpty ? '-' : r.customerName}',
          ),
          if (r.customerPhone.isNotEmpty) pw.Text('Phone: ${r.customerPhone}'),
          pw.Text('Collection: ${_dateTime(r.pickupAt)}'),
          pw.Text('Channel: ${r.channel}'),
          pw.Divider(),
          for (final l in r.lines)
            _row(
              '${l.name} (${l.size}) x${l.quantity}',
              formatRinggit(l.lineTotalSen),
            ),
          pw.Divider(),
          _row('Subtotal', formatRinggit(r.subtotalSen)),
          if (r.voucherDiscountSen > 0)
            _row(
              'Less voucher ${r.voucherCode}',
              formatRinggit(r.voucherDiscountSen),
            ),
          _row('SST rate', '${r.sstRate}%'),
          _row('SST amount', formatRinggit(r.sstSen)),
          pw.Divider(),
          _row('Grand total', formatRinggit(r.grandTotalSen), bold: true),
          if (r.pointsUsed > 0) _row('Points used', '${r.pointsUsed} pts'),
          if (r.pointsEarned > 0) _row('Points earned', '${r.pointsEarned} pts'),
          pw.SizedBox(height: 8),
          for (final p in r.payments)
            _row(
              'Paid (${p.stage}, ${p.method}, ${p.status})',
              formatRinggit(p.amountSen),
            ),
          pw.SizedBox(height: 16),
          pw.Text('Thank you.'),
        ],
      ),
    ),
  );
  return doc.save();
}

pw.Widget _row(String label, String value, {bool bold = false}) {
  final style = bold
      ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
      : const pw.TextStyle();
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(child: pw.Text(label, style: style)),
        pw.Text(value, style: style),
      ],
    ),
  );
}

String _dateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day}/${d.month}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}
