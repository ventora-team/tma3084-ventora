import 'package:material_ui/material_ui.dart';

import '../domain/complaint_box.dart';

enum _ComplaintFilter { all, open, handled, released }

class ComplaintsPage extends StatefulWidget {
  const ComplaintsPage({
    super.key,
    required this.complaints,
    required this.onRelease,
    this.canRelease = true,
  });

  final ComplaintBox complaints;
  final ValueChanged<Complaint> onRelease;
  final bool canRelease;

  @override
  State<ComplaintsPage> createState() => _ComplaintsPageState();
}

class _ComplaintsPageState extends State<ComplaintsPage> {
  _ComplaintFilter _filter = _ComplaintFilter.all;
  final Set<Complaint> _updating = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(widget.complaints.load);
  }

  List<Complaint> _filtered(List<Complaint> items) => switch (_filter) {
    _ComplaintFilter.all => items,
    _ComplaintFilter.open =>
      items.where((c) => c.status == ComplaintStatus.newComplaint).toList(),
    _ComplaintFilter.handled =>
      items.where((c) => c.status == ComplaintStatus.handled).toList(),
    _ComplaintFilter.released =>
      items.where((c) => c.status == ComplaintStatus.released).toList(),
  };

  Future<void> _markHandled(Complaint c) async {
    setState(() => _updating.add(c));
    try {
      await widget.complaints.markHandled(c);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not mark complaint as handled. Try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _updating.remove(c));
    }
  }

  static String _formatTime(DateTime dt) {
    final d = dt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.complaints,
      builder: (context, _) {
        final box = widget.complaints;
        if (box.loading && box.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (box.loadError != null && box.items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    box.loadError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: box.load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final visible = _filtered(box.items);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _filter == _ComplaintFilter.all,
                        onSelected: (_) =>
                            setState(() => _filter = _ComplaintFilter.all),
                      ),
                      ChoiceChip(
                        label: const Text('New'),
                        selected: _filter == _ComplaintFilter.open,
                        onSelected: (_) =>
                            setState(() => _filter = _ComplaintFilter.open),
                      ),
                      ChoiceChip(
                        label: const Text('Handled'),
                        selected: _filter == _ComplaintFilter.handled,
                        onSelected: (_) =>
                            setState(() => _filter = _ComplaintFilter.handled),
                      ),
                      ChoiceChip(
                        label: const Text('Released'),
                        selected: _filter == _ComplaintFilter.released,
                        onSelected: (_) =>
                            setState(() => _filter = _ComplaintFilter.released),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: box.loading ? null : box.load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (box.loading) const LinearProgressIndicator(),
            if (box.loadError != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      box.loadError!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                  TextButton(onPressed: box.load, child: const Text('Retry')),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (visible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: Text('No complaints.')),
              )
            else
              for (final c in visible)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Chip(
                              label: Text(switch (c.status) {
                                ComplaintStatus.newComplaint => 'New',
                                ComplaintStatus.handled => 'Handled',
                                ComplaintStatus.released => 'Released',
                              }),
                            ),
                            Text(c.flaggedByLabel),
                            Text(
                              _formatTime(c.at),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(c.message),
                        if (c.status == ComplaintStatus.handled &&
                            c.handledAt != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Handled at ${_formatTime(c.handledAt!)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (c.status == ComplaintStatus.newComplaint)
                              FilledButton(
                                onPressed: _updating.contains(c)
                                    ? null
                                    : () => _markHandled(c),
                                child: Text(
                                  _updating.contains(c)
                                      ? 'Saving...'
                                      : 'Mark handled',
                                ),
                              ),
                            if (widget.canRelease &&
                                c.status != ComplaintStatus.released)
                              TextButton(
                                onPressed: _updating.contains(c)
                                    ? null
                                    : () => widget.onRelease(c),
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
