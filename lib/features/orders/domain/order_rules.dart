// Order rules from the SRS. Pure Dart, no UI, so they can be tested directly.
// All money here is integer sen (SRS BR-02).

import 'money.dart';

// Parses a ringgit amount typed by staff into sen. Null when it is not a positive number (FR-05).
int? parseTotal(String text) {
  final t = double.tryParse(text.trim());
  return (t != null && t > 0) ? (t * 100).round() : null;
}

// 30% deposit, half-up to whole sen (BR-01). Example: RM 10.05 -> 302 sen.
int depositOf(int totalSen) => roundHalfUp(totalSen * 30, 100);

// The rest of the total is the balance (FR-05).
int balanceOf(int totalSen) => totalSen - depositOf(totalSen);

// Answered when at least one allergy option is chosen, and "Other" has text (FR-03, BR-02).
bool allergyAnswered(Set<String> allergens, String otherText) =>
    allergens.isNotEmpty &&
    (!allergens.contains('Other') || otherText.trim().isNotEmpty);
