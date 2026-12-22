import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../complaints/domain/complaint_box.dart';
import '../../templates/domain/reply_template.dart';
import '../../templates/presentation/reply_templates_page.dart';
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
    this.draftWithLanguage,
    this.templates,
  });

  final DraftReply draft;
  final DraftReplyWithLanguage? draftWithLanguage;
  final ComplaintBox complaints;
  final TextEditingController message;
  final bool released;
  final VoidCallback onChecked;
  final Future<void> Function()? onApproved;
  final TemplateBox? templates;

  @override
  State<ReplyPage> createState() => _ReplyPageState();
}

class _ReplyPageState extends State<ReplyPage> {
  final _reply = TextEditingController();
  ReplyLanguage _language = ReplyLanguage.english;
  bool _busy = false;
  bool _hasDraft = false;
  String? _aiError;
  String? _complaintError;
  bool? _pendingComplaintByHand;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _handOver({required bool byHand}) async {
    final question = widget.message.text.trim();
    if (question.isEmpty) {
      _say("Paste the customer's message first.");
      return;
    }
    setState(() {
      _busy = true;
      _hasDraft = false;
      _aiError = null;
      _complaintError = null;
      _reply.clear();
    });
    try {
      await widget.complaints.add(question, byHand: byHand);
      if (!mounted) return;
      widget.message.clear();
      setState(() => _pendingComplaintByHand = null);
      _say(
        byHand
            ? "Sent to the owner's Complaints page. No AI reply."
            : "This looks like a complaint, so it went to the owner's "
                  'Complaints page. No AI reply.',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _complaintError =
            'Could not save complaint. Check your connection and try again.';
        _pendingComplaintByHand = byHand;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _draft() async {
    final question = widget.message.text.trim();
    if (question.isEmpty) {
      _say("Paste the customer's message first.");
      return;
    }
    if (!widget.released && looksLikeComplaint(question)) {
      await _handOver(byHand: false);
      return;
    }
    widget.onChecked();
    setState(() {
      _busy = true;
      _aiError = null;
      _complaintError = null;
      _pendingComplaintByHand = null;
    });
    try {
      final redacted = stripSensitiveData(question);
      _reply.text = widget.draftWithLanguage != null
          ? await widget.draftWithLanguage!(redacted, language: _language)
          : await widget.draft(redacted);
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

  void _openTemplates() {
    final box = widget.templates ?? TemplateBox();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Reply templates')),
          body: ReplyTemplatesPage(
            templates: box,
            canEdit: false,
            onUse: (text) {
              _useTemplate(text);
              Navigator.of(context).pop();
            },
          ),
        ),
      ),
    );
  }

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
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Reply language:', style: theme.textTheme.bodyMedium),
            for (final lang in ReplyLanguage.values)
              ChoiceChip(
                label: Text(lang.label),
                selected: _language == lang,
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _language = lang),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Builder(
          builder: (context) {
            final draftBtn = FilledButton.icon(
              onPressed: _busy ? null : _draft,
              icon: const Icon(Icons.auto_awesome),
              label: Text(_busy ? 'Drafting...' : 'Draft reply'),
            );
            final complaintBtn = OutlinedButton.icon(
              onPressed: _busy ? null : () => _handOver(byHand: true),
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Mark as complaint'),
            );
            if (MediaQuery.textScalerOf(context).scale(14) > 19) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [draftBtn, const SizedBox(height: 8), complaintBtn],
              );
            }
            return Row(
              children: [
                Expanded(child: draftBtn),
                const SizedBox(width: 12),
                complaintBtn,
              ],
            );
          },
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_complaintError != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _complaintError!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _handOver(
                            byHand: _pendingComplaintByHand ?? true,
                          ),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_aiError != null) ...[
          const SizedBox(height: 16),
          Text(_aiError!, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 8),
          for (final t
              in (widget.templates?.bodiesOrFallback ?? templateReplies))
            Card(
              child: ListTile(
                title: Text(t),
                trailing: const Icon(Icons.north_west),
                onTap: () => _useTemplate(t),
              ),
            ),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _openTemplates,
            icon: const Icon(Icons.quickreply_outlined),
            label: const Text('Browse reply templates'),
          ),
        ),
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
