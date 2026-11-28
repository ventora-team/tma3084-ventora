import 'package:material_ui/material_ui.dart';

import '../domain/complaint_box.dart';

class ComplaintsPage extends StatelessWidget {
  const ComplaintsPage({
    super.key,
    required this.complaints,
    required this.onRelease,
  });

  final ComplaintBox complaints;
  final ValueChanged<Complaint> onRelease;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: complaints,
      builder: (context, _) {
        if (complaints.items.isEmpty) {
          return const Center(child: Text('No complaints.'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final c in complaints.items)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Chip(
                            label: Text(
                              c.status == ComplaintStatus.newComplaint
                                  ? 'New'
                                  : 'Handled',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            c.byHand ? 'Flagged by staff' : 'Flagged by app',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(c.message),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (c.status == ComplaintStatus.newComplaint)
                            FilledButton(
                              onPressed: () => complaints.markHandled(c),
                              child: const Text('Mark handled'),
                            ),
                          TextButton(
                            onPressed: () => onRelease(c),
                            child: const Text('Release to reply flow'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
