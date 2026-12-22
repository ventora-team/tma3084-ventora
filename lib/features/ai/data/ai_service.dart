import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../menu/data/menu_repository.dart';

/// Thrown when the AI gives no draft. The app then offers template replies (FR-AI-01).
class AiUnavailable implements Exception {
  const AiUnavailable(this.reason);

  /// `daily_limit` when the shop's 100 drafts for today are used up, otherwise a short cause.
  final String reason;

  String get message => reason == 'daily_limit'
      ? "Today's 100 AI drafts are used up. Use a template reply."
      : 'AI is unavailable. Use a template reply.';
}

typedef DraftReply = Future<String> Function(String question);

final _currencyPattern = RegExp(
  r'\b(?:RM|MYR)\s*\d+(?:[.,]\d+)?|\$\s*\d+(?:[.,]\d+)?',
  caseSensitive: false,
);
final _financeTermPattern = RegExp(
  r'\b(deposit|payment|paid|balance|total|price|refund)\b([^.\n]{0,20}?)\d+(?:[.,]\d+)?%?',
  caseSensitive: false,
);

/// Removes financial numbers (currency, deposits, balances) before sending to AI (AI-02).
String stripFinancialNumbers(String text) => text
    .replaceAll(_currencyPattern, '[amount]')
    .replaceAllMapped(_financeTermPattern, (m) => '${m[1]}${m[2]}[amount]');

/// Asks the ai-reply-draft Edge Function for a draft. The Gemini key stays in Supabase.
Future<String> draftWithSupabase(String question) async {
  try {
    final menuItems = await MenuRepository().fetchItems();
    final menu = [
      for (final item in menuItems)
        {
          'name': item.name,
          'category': item.category,
          'available': item.available,
        },
    ];
    final res = await Supabase.instance.client.functions
        .invoke(
          'ai-reply-draft',
          body: {'question': stripFinancialNumbers(question), 'menu': menu},
        )
        .timeout(const Duration(seconds: 10));
    final data = res.data;
    final draft = data is Map ? data['draft'] : null;
    if (draft is String && draft.trim().isNotEmpty) return draft.trim();
    throw const AiUnavailable('empty');
  } on AiUnavailable {
    rethrow;
  } on FunctionException catch (e) {
    final details = e.details;
    final limit = details is Map && details['reason'] == 'daily_limit';
    throw AiUnavailable(limit ? 'daily_limit' : 'status ${e.status}');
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
