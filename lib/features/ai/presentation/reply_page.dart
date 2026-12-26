import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../complaints/domain/complaint_box.dart';
import '../../enquiries/domain/enquiry.dart';
import '../../enquiries/domain/whatsapp_link.dart';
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
    this.enquiries,
    this.onOpenEnquiries,
    this.onOpenUrl,
  });

  final DraftReply draft;
  final DraftReplyWithLanguage? draftWithLanguage;
  final ComplaintBox complaints;
  final TextEditingController message;
  final bool released;
  final VoidCallback onChecked;
  final Future<void> Function()? onApproved;
  final TemplateBox? templates;
  final EnquiryBox? enquiries;
  final VoidCallback? onOpenEnquiries;
  final Future<bool> Function(Uri uri)? onOpenUrl;

  @override
  State<ReplyPage> createState() => _ReplyPageState();
}

class _ReplyPageState extends State<ReplyPage> {
  final _reply = TextEditingController();
  ReplyLanguage _language = ReplyLanguage.english;
  CommChannel _replyChannel = CommChannel.ai;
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
    final wasReleased = widget.released;
    if (!wasReleased && looksLikeComplaint(question)) {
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
          ? await widget.draftWithLanguage!(
              redacted,
              language: _language,
              released: wasReleased,
            )
          : await widget.draft(redacted);
      _replyChannel = CommChannel.ai;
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
    _replyChannel = CommChannel.template;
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

  Future<void> _recordCommLog(CommChannel channel, String text) async {
    final box = widget.enquiries;
    final trimmed = text.trim();
    if (box == null || trimmed.isEmpty) return;
    final summary = trimmed.length > 1000
        ? trimmed.substring(0, 1000)
        : trimmed;
    try {
      await box.addCommLog(channel: channel, summary: summary);
    } catch (_) {}
  }

  Future<void> _approve() async {
    final text = _reply.text.trim();
    if (text.isEmpty) {
      _say('Enter a reply first.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: _reply.text));
    if (_replyChannel == CommChannel.ai) {
      await widget.onApproved?.call();
    }
    await _recordCommLog(_replyChannel, _reply.text);
    if (!mounted) return;
    _say('Copied. Paste it to the customer.');
  }

  Future<void> _openInWhatsApp() async {
    final text = _reply.text.trim();
    if (text.isEmpty) {
      _say('Enter a reply first.');
      return;
    }
    final uri = buildWhatsAppUri(text: text);
    final launched = await (widget.onOpenUrl ?? openExternalUri)(uri);
    if (!launched) {
      if (mounted) {
        _say('Could not open WhatsApp. Use Approve and copy instead.');
      }
      return;
    }
    await _recordCommLog(CommChannel.whatsapp, text);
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
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: _openTemplates,
              icon: const Icon(Icons.quickreply_outlined),
              label: const Text('Browse reply templates'),
            ),
            if (widget.onOpenEnquiries != null)
              TextButton.icon(
                onPressed: widget.onOpenEnquiries,
                icon: const Icon(Icons.question_answer_outlined),
                label: const Text('Open enquiries'),
              ),
          ],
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _approve,
                icon: const Icon(Icons.check),
                label: const Text('Approve and copy'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _openInWhatsApp,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open in WhatsApp'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
