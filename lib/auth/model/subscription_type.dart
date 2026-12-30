/// Billing period of a membership. [value] is what the server and website save.
enum SubscriptionType {
  months('months'),
  years('years');

  const SubscriptionType(this.value);
  final String value;

  /// Reads a saved value. Older app versions saved the plan's description,
  /// such as "Month" or "Annual". Returns null when there is no membership.
  static SubscriptionType? fromSaved(Object? raw) {
    final text = (raw ?? '').toString().trim().toLowerCase();
    if (text.startsWith('month')) return SubscriptionType.months;
    if (text.startsWith('year') || text.startsWith('annual')) {
      return SubscriptionType.years;
    }
    return null;
  }

  /// Reads the period from a plan, where a year may be saved as 12 months.
  static SubscriptionType fromPlanInterval({
    required String units,
    required int length,
  }) {
    final isYearly = fromSaved(units) == SubscriptionType.years || length >= 12;
    return isYearly ? SubscriptionType.years : SubscriptionType.months;
  }
}
