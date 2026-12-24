// Order rules from the SRS. Pure Dart, no UI, so they can be tested directly.

// FR-05: Parses a positive total.
double? parseTotal(String text) {
  final total = double.tryParse(text.trim());
  return (total != null && total > 0) ? total : null;
}

// FR-05: 30% deposit.
double depositOf(double total) => total * 0.3;

// FR-05: Remaining balance.
double balanceOf(double total) => total - depositOf(total);

// FR-03: Valid allergy options.
const validAllergyOptions = {
  'None',
  'Nuts',
  'Dairy',
  'Eggs',
  'Gluten',
  'Other',
};

/// FR-03: Checks whether the allergy answer is valid.
bool allergyAnswered(Set<String> allergens, String otherText) {
  if (allergens.isEmpty) return false;

  if (!validAllergyOptions.containsAll(allergens)) {
    return false;
  }

  // "None" cannot be selected with another allergy.
  if (allergens.contains('None') && allergens.length > 1) {
    return false;
  }

  // "Other" requires a description.
  if (allergens.contains('Other') && otherText.trim().isEmpty) {
    return false;
  }

  return true;
}

/// FR-01: Checks customer information requirements.
String? customerProblem({
  required String channel,
  required String name,
  required String phone,
  required DateTime pickupAt,
  required DateTime now,
}) {
  final cleanName = name.trim();
  final cleanPhone = phone.trim();

  // Walk-in sales can be recorded without customer details.
  if (channel == 'Walk-in') {
    return null;
  }

  // Other channels require a customer name.
  if (cleanName.isEmpty) {
    return 'Please enter the customer name.';
  }

  // Future pickup orders require a phone number.
  if (pickupAt.isAfter(now) && cleanPhone.isEmpty) {
    return 'Please enter the customer phone number for future pickup orders.';
  }

  return null;
}

/// FR-04: Pickup must be between 9:00 AM and 10:00 PM.
bool withinOperatingHours(DateTime pickup) {
  final minutes = pickup.hour * 60 + pickup.minute;

  const openingTime = 9 * 60;
  const closingTime = 22 * 60;

  return minutes >= openingTime && minutes <= closingTime;
}
