import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../complaints/domain/complaint_box.dart';
import '../data/ai_service.dart';

class ReplyPage extends StatefulWidget {
  const ReplyPage({
    super.key,
    required this.draft,
    required this.complaints,
    required this.message,
    required this.released,
    required this.onChecked,
    this.onApproved,
  });

  final DraftReply draft;
  final ComplaintBox complaints;
  final TextEditingController message;
  final bool released;
  final VoidCallback onChecked;
  final Future<void> Function()? onApproved;

  @override
  State<ReplyPage> createState() => _ReplyPageState();
}

class _ReplyPageState extends State<ReplyPage> {
  final _reply = TextEditingController();
  bool _busy = false;
  bool _hasDraft = false;
  String? _aiError;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void _handOver({required bool byHand}) {
    if (widget.message.text.trim().isEmpty) {
      _say("Paste the customer's message first.");
      return;
    }
    widget.complaints.add(widget.message.text.trim(), byHand: byHand);
    widget.message.clear();
    setState(() {
      _hasDraft = false;
      _aiError = null;
      _reply.clear();
    });
    _say(
      byHand
          ? "Sent to the owner's Complaints page. No AI reply."
          : "This looks like a complaint, so it went to the owner's "
                'Complaints page. No AI reply.',
    );
  }

  Future<void> _draft() async {
    final question = widget.message.text.trim();
    if (question.isEmpty) {
      _say("Paste the customer's message first.");
      return;
    }
    if (!widget.released && looksLikeComplaint(question)) {
      _handOver(byHand: false);
      return;
    }
    widget.onChecked();
    setState(() {
      _busy = true;
      _aiError = null;
    });
    try {
      _reply.text = await widget.draft(question);
      _hasDraft = true;
    } on AiUnavailable catch (e) {
      _aiError = e.message;
      _hasDraft = false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _useTemplate(String text) => setState(() {
    _reply.text = text;
    _hasDraft = true;
  });

  Future<void> _approve() async {
    await Clipboard.setData(ClipboardData(text: _reply.text));
    await widget.onApproved?.call();
    if (!mounted) return;
    _say('Copied. Paste it to the customer.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: widget.message,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: "Customer's message",
            hintText: 'Paste the WhatsApp or Instagram message here',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : _draft,
                icon: const Icon(Icons.auto_awesome),
                label: Text(_busy ? 'Drafting...' : 'Draft reply'),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _handOver(byHand: true),
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Mark as complaint'),
            ),
          ],
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_aiError != null) ...[
          const SizedBox(height: 16),
          Text(_aiError!, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 8),
          for (final t in templateReplies)
            Card(
              child: ListTile(
                title: Text(t),
                trailing: const Icon(Icons.north_west),
                onTap: () => _useTemplate(t),
              ),
            ),
        ],
        if (_hasDraft) ...[
          const SizedBox(height: 16),
          Text(
            'Draft: check and edit before sending',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _reply,
            minLines: 3,
            maxLines: 10,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _approve,
            icon: const Icon(Icons.check),
            label: const Text('Approve and copy'),
          ),
        ],
      ],
    );
  }
}
