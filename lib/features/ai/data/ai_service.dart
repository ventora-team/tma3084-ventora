import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../menu/data/menu_repository.dart';

/// Thrown when the AI gives no draft. The app then offers template replies (FR-AI-01).
class AiUnavailable implements Exception {
  const AiUnavailable(this.reason);

  /// `daily_limit`, `timeout`, `unauthorized`, `complaint`, or a short cause.
  final String reason;

  String get message => switch (reason) {
    'daily_limit' => "Today's 100 AI drafts are used up. Use a template reply.",
    'timeout' => 'AI took too long to reply. Use a template reply.',
    'unauthorized' =>
      'Staff login required to use AI. Sign in again or use a template reply.',
    'complaint' => 'Complaint messages go to the owner, not the AI. Use a template reply if needed.',
    _ => 'AI is unavailable. Use a template reply.',
  };
}

enum ReplyLanguage {
  english('en', 'English'),
  malay('ms', 'Malay');

  const ReplyLanguage(this.code, this.label);

  final String code;
  final String label;
}

typedef DraftReply = Future<String> Function(String question);
typedef DraftReplyWithLanguage = Future<String> Function(
  String question, {
  required ReplyLanguage language,
  bool released,
});

final _currencyPattern = RegExp(
  r'\b(?:RM|MYR)\s*\d+(?:[.,]\d+)?|\$\s*\d+(?:[.,]\d+)?',
  caseSensitive: false,
);
final _financeTermPattern = RegExp(
  r'\b(deposit|payment|paid|balance|total|price|refund)\b([^.\n]{0,20}?)\d+(?:[.,]\d+)?%?',
  caseSensitive: false,
);
final _phonePattern = RegExp(
  r'(?:\+?60[\s\-]?|0)(?:1\d[\s\-]?\d{3,4}[\s\-]?\d{4}|[3-9]\d?[\s\-]?\d{3,4}[\s\-]?\d{3,4})\b',
);
final _nameIntroPattern = RegExp(
  r"\b([Mm]y name is|[Nn]ama saya|I am|I'm|i am|i'm|[Tt]his is)\s+([A-Z][a-z]+(?:\s+(?:bin|binti|a/l|a/p)\s+[A-Z][a-z]+|\s+[A-Z][a-z]+){0,2})",
);

/// Removes financial numbers (currency, deposits, balances) before sending to AI (AI-02).
String stripFinancialNumbers(String text) => text
    .replaceAll(_currencyPattern, '[amount]')
    .replaceAllMapped(_financeTermPattern, (m) => '${m[1]}${m[2]}[amount]');

/// Removes Malaysian phone numbers before sending to AI (A3, NFR-AI-04).
String stripPhoneNumbers(String text) =>
    text.replaceAll(_phonePattern, '[phone]');

/// Removes self-introduced customer names before sending to AI (A3, NFR-AI-04).
String stripNames(String text) =>
    text.replaceAllMapped(_nameIntroPattern, (m) => '${m[1]} [name]');

/// Removes names, phone numbers, and financial numbers before sending to AI.
String stripSensitiveData(String text) =>
    stripFinancialNumbers(stripPhoneNumbers(stripNames(text)));

/// Menu sent as context for the draft. Optional: if it can't load, the draft
/// is still requested without it.
Future<List<Map<String, Object>>> _menuForDraft() async {
  try {
    final items = await MenuRepository().fetchItems();
    return [
      for (final item in items)
        {
          'name': item.name,
          'category': item.category,
          'available': item.available,
        },
    ];
  } catch (_) {
    return const [];
  }
}

/// Asks the ai-reply-draft Edge Function for a draft. The Gemini key stays in Supabase.
Future<String> draftWithSupabase(
  String question, {
  ReplyLanguage language = ReplyLanguage.english,
  bool released = false,
}) async {
  try {
    final menu = await _menuForDraft();
    final res = await Supabase.instance.client.functions
        .invoke(
          'ai-reply-draft',
          body: {
            'question': stripSensitiveData(question),
            'language': language.code,
            'menu': menu,
            if (released) 'released': true,
          },
        )
        .timeout(const Duration(seconds: 10));
    final data = res.data;
    final draft = data is Map ? data['draft'] : null;
    if (draft is String && draft.trim().isNotEmpty) return draft.trim();
    throw const AiUnavailable('empty');
  } on AiUnavailable {
    rethrow;
  } on TimeoutException {
    throw const AiUnavailable('timeout');
  } on FunctionException catch (e) {
    final details = e.details;
    final reason = details is Map ? details['reason'] : null;
    if (reason == 'daily_limit') throw const AiUnavailable('daily_limit');
    if (reason == 'timeout') throw const AiUnavailable('timeout');
    if (reason == 'complaint') throw const AiUnavailable('complaint');
    if (reason == 'unauthorized' || e.status == 401) {
      throw const AiUnavailable('unauthorized');
    }
    throw AiUnavailable('status ${e.status}');
  } catch (_) {
    throw const AiUnavailable('network');
  }
}

/// Records AI reply approval in the owner's activity log (best-effort).
Future<void> logAiApproval() async {
  try {
    await Supabase.instance.client
        .rpc(
          'log_event',
          params: {
            'p_type': 'ai_approval',
            'p_summary': 'Approved AI reply draft',
          },
        )
        .timeout(const Duration(seconds: 5));
  } catch (_) {}
}

// shortcut: keyword list only (English and Malay), upgrade to an AI or rule check when FR-AI-02 is built fully.
final _complaintWords = RegExp(
  r'\b(complain\w*|refund|wrong|late|rude|disappointed|terrible|spoil\w*|'
  r'aduan|rosak|salah|lambat|kecewa|teruk|basi)\b',
  caseSensitive: false,
);

/// True when a message looks like a complaint. Complaints get no AI reply (FR-AI-02).
bool looksLikeComplaint(String message) => _complaintWords.hasMatch(message);

/// Canned replies staff can use when the AI is down or the daily cap is used up.
const templateReplies = [
  'Hi, thank you for messaging Mawar Cake House! Let me check and get back to you shortly.',
  'Sorry, that cake is not available today. Would you like to see what we have instead?',
  'Thank you for your order. A deposit confirms it, and we will message you when it is ready.',
];
