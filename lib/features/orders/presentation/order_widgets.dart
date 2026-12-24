import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper_card.dart';
import '../domain/order.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      OrderStatus.pendingConfirmation => const Color(0xFFF5E6C4),
      OrderStatus.confirmed => const Color(0xFFEBDDF5),
      OrderStatus.preparing => const Color(0xFFD8EAF6),
      OrderStatus.ready => const Color(0xFFDDEFD9),
      OrderStatus.completed => const Color(0xFFE0E0E0),
      OrderStatus.cancelled => const Color(0xFFF6D5D5),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        status.label,
        style: const TextStyle(color: kInk, fontSize: 12),
      ),
    );
  }
}

/// A label on the left and a value on the right; wraps at large text sizes.
class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [Text(label), Text(value)],
      ),
    ),
  );
}

/// The order progress line: a ticked circle for each step already passed.
class OrderSteps extends StatelessWidget {
  const OrderSteps({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final s in OrderStatus.values)
        if (s != OrderStatus.cancelled)
          Expanded(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: s.index < status.index
                      ? const Color(0xFFDDEFD9)
                      : s == status
                      ? const Color(0xFFD8EAF6)
                      : const Color(0xFFF3E9E2),
                  child: s.index < status.index
                      ? const Icon(Icons.check, size: 14, color: kInk)
                      : null,
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    s.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: s == status
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
    ],
  );
}
