/// Returns true for any normal email address, including ones with `+` or a
/// long ending such as `.online`.
bool isValidEmail(String email) =>
    RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)*\.[^\s@.]{2,}$')
        .hasMatch(email.trim());

/// Removes spaces and symbols from a phone number typed with its country code,
/// or returns null when the country code or digits are missing.
String? toInternationalPhone(String phone) {
  final trimmed = phone.trim();
  final digits = trimmed.replaceAll(RegExp(r'\D'), '');
  final isValid =
      trimmed.startsWith('+') && digits.length >= 8 && digits.length <= 15;
  return isValid ? '+$digits' : null;
}
