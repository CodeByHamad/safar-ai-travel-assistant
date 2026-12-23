/// Shared form and account-service checks, performed before network requests.
abstract final class SafarValidation {
  static final _letters = RegExp(r'\p{L}', unicode: true);
  static final _nameCharacters = RegExp(
    r"^[\p{L}\p{M} .’'\-]+$",
    unicode: true,
  );
  static final _control = RegExp(r'[\x00-\x1f\x7f]');
  static final _localEmail = RegExp(r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+$");
  static final _domainLabel = RegExp(
    r'^[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?$',
  );

  static String? name(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your full name.';
    if (text.length > 100)
      return 'Use no more than 100 characters for your name.';
    if (!_nameCharacters.hasMatch(text) ||
        _letters.allMatches(text).length < 2 ||
        !text.startsWith(_letters)) {
      return 'Use letters for your name, with spaces, apostrophes or hyphens.';
    }
    return null;
  }

  static String? businessName(String? value) {
    final text = value?.trim() ?? '';
    if (text.length < 2 ||
        text.length > 120 ||
        _control.hasMatch(text) ||
        !_letters.hasMatch(text)) {
      return 'Enter a business name between 2 and 120 characters.';
    }
    return null;
  }

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your email address.';
    if (text.length > 254 || _control.hasMatch(text))
      return 'Enter a valid email address.';
    final parts = text.split('@');
    if (parts.length != 2) return 'Enter a valid email address.';
    final local = parts.first, domain = parts.last;
    if (local.isEmpty ||
        local.length > 64 ||
        !_localEmail.hasMatch(local) ||
        local.startsWith('.') ||
        local.endsWith('.') ||
        local.contains('..')) {
      return 'Enter a valid email address.';
    }
    final labels = domain.split('.');
    if (domain.length > 253 ||
        labels.length < 2 ||
        labels.any(
          (s) => s.isEmpty || s.length > 63 || !_domainLabel.hasMatch(s),
        )) {
      return 'Enter a valid email address.';
    }
    if (!RegExp(r'^[A-Za-z]{2,63}$').hasMatch(labels.last) &&
        !labels.last.toLowerCase().startsWith('xn--')) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? normalizedPhone(String? value, {bool allowLandline = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty ||
        text.length > 32 ||
        !RegExp(r'^[+0-9 ()-]+$').hasMatch(text))
      return null;
    var number = text.replaceAll(RegExp(r'[ ()-]'), '');
    if (number.startsWith('00')) number = '+${number.substring(2)}';
    if (RegExp(r'^03\d{9}$').hasMatch(number))
      number = '+92${number.substring(1)}';
    if (RegExp(r'^3\d{9}$').hasMatch(number)) number = '+92$number';
    if (allowLandline && RegExp(r'^0[24-9]\d{8,9}$').hasMatch(number))
      number = '+92${number.substring(1)}';
    if (allowLandline && RegExp(r'^[24-9]\d{8,9}$').hasMatch(number))
      number = '+92$number';
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number)) return null;
    if (number.startsWith('+92') &&
        !RegExp(r'^\+923\d{9}$').hasMatch(number) &&
        !(allowLandline && RegExp(r'^\+92[24-9]\d{8,9}$').hasMatch(number)))
      return null;
    final national = number.startsWith('+92')
        ? number.substring(3)
        : number.substring(1);
    if (national.split('').toSet().length < 2) return null;
    return number;
  }

  static String? phone(String? value) => normalizedPhone(value) == null
      ? 'Enter a valid mobile number, e.g. 03001234567 or +923001234567.'
      : null;
  static String? businessPhone(String? value) =>
      normalizedPhone(value, allowLandline: true) == null
      ? 'Enter a valid phone number with its country or area code.'
      : null;
  static String? password(String? value) => (value?.length ?? 0) < 8
      ? 'Use at least 8 characters for your password.'
      : null;
  static void requireValid(String? error) {
    if (error != null) throw ArgumentError(error);
  }
}
