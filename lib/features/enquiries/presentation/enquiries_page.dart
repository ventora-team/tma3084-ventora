import 'package:material_ui/material_ui.dart';

import '../domain/enquiry.dart';

/// Filter mode for enquiries list.
enum _EnquiryFilter { all, open, resolved }

/// Filter mode for communication history dates.
enum _DateFilter { any, today, last7Days }

/// Enquiries and communication history screen (FR-17, UI-14).
class EnquiriesPage extends StatefulWidget {
  const EnquiriesPage({
    super.key,
    required this.enquiries,
    required this.isManager,
    required this.isStrictOwner,
    required this.currentUserId,
  });

  final EnquiryBox enquiries;

  /// True for Owner and Admin (can assign and reopen resolved enquiries).
  final bool isManager;

  /// True only for Owner (can soft-delete and restore history in 30-day Trash).
  final bool isStrictOwner;

  final String currentUserId;

  @override
  State<EnquiriesPage> createState() => _EnquiriesPageState();
}

class _EnquiriesPageState extends State<EnquiriesPage> {
  bool _showHistory = false;
  bool _showTrash = false;
  bool _saving = false;
  _EnquiryFilter _statusFilter = _EnquiryFilter.all;
  CommChannel? _channelFilter;
  String? _staffFilter;
  _DateFilter _dateFilter = _DateFilter.any;

  @override
  void initState() {
    super.initState();
    final box = widget.enquiries;
    if (!box.loaded && !box.loading) {
      box.load();
    }
  }

  void _say(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$d/$m/${local.year}';
  }

  Future<void> _showNewEnquiryDialog() async {
    final messageCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final orderCtrl = TextEditingController();
    String? assignedTo;
    String? errorText;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New enquiry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Customer name (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone number (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: orderCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Order ID (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageCtrl,
                  maxLines: 3,
                  maxLength: 2000,
                  decoration: InputDecoration(
                    labelText: 'Enquiry message',
                    border: const OutlineInputBorder(),
                    errorText: errorText,
                  ),
                ),
                if (widget.isManager) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: assignedTo,
                    decoration: const InputDecoration(
                      labelText: 'Assign to',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Unassigned'),
                      ),
                      for (final s in widget.enquiries.activeStaff)
                        DropdownMenuItem<String?>(
                          value: s.id,
                          child: Text(s.name),
                        ),
                    ],
                    onChanged: (v) => setDialogState(() => assignedTo = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (messageCtrl.text.trim().isEmpty) {
                  setDialogState(
                    () => errorText = 'Enter the enquiry details.',
                  );
                  return;
                }
                final rawOrder = orderCtrl.text.trim();
                if (rawOrder.isNotEmpty && int.tryParse(rawOrder) == null) {
                  setDialogState(
                    () => errorText = 'Order ID must be a number.',
                  );
                  return;
                }
                Navigator.pop(context, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final msg = messageCtrl.text;
    final name = nameCtrl.text;
    final phone = phoneCtrl.text;
    final orderId = int.tryParse(orderCtrl.text.trim());
    messageCtrl.dispose();
    nameCtrl.dispose();
    phoneCtrl.dispose();
    orderCtrl.dispose();

    if (saved != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.enquiries.createEnquiry(
        message: msg,
        customerName: name,
        customerPhone: phone,
        orderId: orderId,
        assignedTo: widget.isManager ? assignedTo : null,
      );
      if (mounted) _say('Enquiry logged.');
    } catch (_) {
      if (mounted) _say('Could not save enquiry. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showAssignDialog(Enquiry enquiry) async {
    String? selected = enquiry.assignedTo;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Assign ${enquiry.reference}'),
          content: DropdownButtonFormField<String?>(
            initialValue:
                widget.enquiries.activeStaff.any((s) => s.id == selected)
                ? selected
                : null,
            decoration: const InputDecoration(
              labelText: 'Staff member',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Unassigned'),
              ),
              for (final s in widget.enquiries.activeStaff)
                DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
            ],
            onChanged: (v) => setDialogState(() => selected = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.enquiries.assign(
        enquiry.id,
        selected,
        isManager: widget.isManager,
      );
    } catch (_) {
      if (mounted) _say('Could not update assignment. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _runAction(Future<void> Function() action, String error) async {
    setState(() => _saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) _say(error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<Enquiry> _filteredEnquiries() {
    return widget.enquiries.enquiries.where((e) {
      return switch (_statusFilter) {
        _EnquiryFilter.all => true,
        _EnquiryFilter.open => e.isOpen,
        _EnquiryFilter.resolved => e.isResolved,
      };
    }).toList();
  }

  List<CommLogEntry> _filteredLog() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekAgo = todayStart.subtract(const Duration(days: 6));

    return widget.enquiries.commLog.where((entry) {
      if (_showTrash) {
        if (!entry.isDeleted) return false;
      } else {
        if (entry.isDeleted) return false;
      }
      if (!widget.isManager && entry.actorId != widget.currentUserId) {
        return false;
      }
      if (_channelFilter != null && entry.channel != _channelFilter) {
        return false;
      }
      if (_staffFilter != null && entry.actorId != _staffFilter) {
        return false;
      }
      final created = entry.createdAt.toLocal();
      if (_dateFilter == _DateFilter.today && created.isBefore(todayStart)) {
        return false;
      }
      if (_dateFilter == _DateFilter.last7Days && created.isBefore(weekAgo)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.enquiries,
      builder: (context, _) {
        final box = widget.enquiries;
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ChoiceChip(
                        label: const Text('Enquiries'),
                        selected: !_showHistory,
                        onSelected: (_) => setState(() => _showHistory = false),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('History'),
                        selected: _showHistory,
                        onSelected: (_) => setState(() => _showHistory = true),
                      ),
                    ],
                  ),
                  if (!_showHistory)
                    FilledButton.icon(
                      onPressed: _saving ? null : _showNewEnquiryDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('New enquiry'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(enquiryRetentionNote, style: theme.textTheme.bodySmall),
              if (box.loadError != null) ...[
                const SizedBox(height: 8),
                Text(
                  box.loadError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              if (box.loading && !box.loaded)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!_showHistory)
                Expanded(child: _buildEnquiriesList())
              else
                Expanded(child: _buildHistoryList()),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEnquiriesList() {
    final items = _filteredEnquiries();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _statusFilter == _EnquiryFilter.all,
              onSelected: (_) =>
                  setState(() => _statusFilter = _EnquiryFilter.all),
            ),
            ChoiceChip(
              label: const Text('Open'),
              selected: _statusFilter == _EnquiryFilter.open,
              onSelected: (_) =>
                  setState(() => _statusFilter = _EnquiryFilter.open),
            ),
            ChoiceChip(
              label: const Text('Resolved'),
              selected: _statusFilter == _EnquiryFilter.resolved,
              onSelected: (_) =>
                  setState(() => _statusFilter = _EnquiryFilter.resolved),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('No enquiries found.'))
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _enquiryCard(items[index]),
                ),
        ),
      ],
    );
  }

  Widget _enquiryCard(Enquiry e) {
    final theme = Theme.of(context);
    final assignee = widget.enquiries.staffName(e.assignedTo);
    final details = <String>[
      if (e.customerName != null) e.customerName!,
      if (e.customerPhone != null) e.customerPhone!,
      if (e.orderId != null) 'Order #${e.orderId}',
      'Assigned: $assignee',
      _formatDate(e.createdAt),
    ];

    return Card(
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
                Text(
                  e.reference,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Chip(
                  label: Text(e.isOpen ? 'Open' : 'Resolved'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(e.message),
            const SizedBox(height: 6),
            Text(details.join(' · '), style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (widget.isManager)
                  TextButton(
                    onPressed: _saving ? null : () => _showAssignDialog(e),
                    child: const Text('Assign'),
                  ),
                if (e.isOpen)
                  OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => _runAction(
                            () => widget.enquiries.resolve(e.id),
                            'Could not resolve enquiry. Try again.',
                          ),
                    child: const Text('Mark resolved'),
                  ),
                if (e.isResolved && widget.isManager)
                  OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => _runAction(
                            () => widget.enquiries.reopen(
                              e.id,
                              isManager: widget.isManager,
                              actorId: widget.currentUserId,
                            ),
                            'Could not reopen enquiry. Try again.',
                          ),
                    child: const Text('Reopen'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryList() {
    final items = _filteredLog();
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('All types'),
              selected: _channelFilter == null,
              onSelected: (_) => setState(() => _channelFilter = null),
            ),
            for (final c in CommChannel.values)
              ChoiceChip(
                label: Text(c.label),
                selected: _channelFilter == c,
                onSelected: (_) => setState(() => _channelFilter = c),
              ),
            ChoiceChip(
              label: const Text('Any date'),
              selected: _dateFilter == _DateFilter.any,
              onSelected: (_) => setState(() => _dateFilter = _DateFilter.any),
            ),
            ChoiceChip(
              label: const Text('Today'),
              selected: _dateFilter == _DateFilter.today,
              onSelected: (_) =>
                  setState(() => _dateFilter = _DateFilter.today),
            ),
            ChoiceChip(
              label: const Text('Last 7 days'),
              selected: _dateFilter == _DateFilter.last7Days,
              onSelected: (_) =>
                  setState(() => _dateFilter = _DateFilter.last7Days),
            ),
            if (widget.isStrictOwner)
              FilterChip(
                label: const Text('Trash (30d)'),
                selected: _showTrash,
                onSelected: (v) => setState(() => _showTrash = v),
              ),
          ],
        ),
        if (widget.isManager && widget.enquiries.staff.isNotEmpty) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            initialValue: _staffFilter,
            decoration: const InputDecoration(
              labelText: 'Filter by staff',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All staff'),
              ),
              for (final s in widget.enquiries.staff)
                DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
            ],
            onChanged: (v) => setState(() => _staffFilter = v),
          ),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    _showTrash
                        ? 'Trash is empty.'
                        : 'No communication history found.',
                  ),
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = items[index];
                    final daysLeft = entry.daysLeftInTrash(now);
                    final meta = <String>[
                      entry.channel.label,
                      widget.enquiries.staffName(entry.actorId),
                      if (entry.customerPhone != null) entry.customerPhone!,
                      _formatDate(entry.createdAt),
                      if (entry.isDeleted && daysLeft != null)
                        'Trash: ${daysLeft}d left',
                    ];
                    return Card(
                      child: ListTile(
                        title: Text(entry.summary),
                        subtitle: Text(meta.join(' · ')),
                        trailing: widget.isStrictOwner
                            ? (entry.isDeleted
                                  ? TextButton(
                                      onPressed: _saving
                                          ? null
                                          : () => _runAction(
                                              () => widget.enquiries
                                                  .restoreCommLog(
                                                    entry.id,
                                                    isStrictOwner:
                                                        widget.isStrictOwner,
                                                  ),
                                              'Could not restore entry.',
                                            ),
                                      child: const Text('Restore'),
                                    )
                                  : IconButton(
                                      tooltip: 'Move to Trash',
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: _saving
                                          ? null
                                          : () => _runAction(
                                              () => widget.enquiries
                                                  .softDeleteCommLog(
                                                    entry.id,
                                                    isStrictOwner:
                                                        widget.isStrictOwner,
                                                    ownerId:
                                                        widget.currentUserId,
                                                  ),
                                              'Could not delete entry.',
                                            ),
                                    ))
                            : null,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
