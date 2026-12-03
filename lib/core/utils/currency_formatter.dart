/// Indian Rupee helpers.
///
/// All monetary values are persisted as integer paise. These helpers are the
/// only place where paise are converted to and from human-readable rupee text.
abstract final class AppMoney {
  static const String symbol = '₹';
  static const int paisePerRupee = 100;

  /// Formats paise using Indian digit grouping (e.g. ₹1,23,456.78).
  ///
  /// Set [showPaise] to false to hide ".00" for whole-rupee amounts.
  static String format(
    int amountPaise, {
    bool showPaise = true,
    bool withSymbol = true,
    bool showSign = false,
  }) {
    final negative = amountPaise < 0;
    final absolute = amountPaise.abs();
    final rupees = absolute ~/ paisePerRupee;
    final paise = absolute % paisePerRupee;

    final grouped = _groupIndian(rupees.toString());
    final hasPaise = paise != 0;
    final decimals = (showPaise || hasPaise)
        ? '.${paise.toString().padLeft(2, '0')}'
        : '';

    final sign = negative ? '-' : (showSign ? '+' : '');
    final body = '$grouped$decimals';
    return withSymbol ? '$sign$symbol$body' : '$sign$body';
  }

  /// Formats a value for use inside a text field (no currency symbol).
  static String formatForInput(int amountPaise) {
    final absolute = amountPaise.abs();
    final rupees = absolute ~/ paisePerRupee;
    final paise = absolute % paisePerRupee;
    final grouped = _groupIndian(rupees.toString());
    return amountPaise < 0
        ? '-$grouped.${paise.toString().padLeft(2, '0')}'
        : '$grouped.${paise.toString().padLeft(2, '0')}';
  }

  /// Parses user-entered rupees into integer paise.
  ///
  /// Returns null for empty, zero, negative, malformed, or >2-decimal input.
  /// Commas, spaces and the rupee symbol are ignored.
  static int? tryParseToPaise(String raw) {
    var cleaned = raw.trim();
    cleaned = cleaned.replaceAll(symbol, '');
    cleaned = cleaned.replaceAll(',', '');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return null;

    final match = RegExp(r'^(\d{1,12})(?:\.(\d{1,2}))?$').firstMatch(cleaned);
    if (match == null) return null;

    final rupees = int.tryParse(match.group(1)!);
    if (rupees == null) return null;

    final fractionRaw = match.group(2);
    final paise = fractionRaw == null
        ? 0
        : int.parse(fractionRaw.padRight(2, '0'));
    final total = (rupees * paisePerRupee) + paise;
    if (total <= 0) return null;
    return total;
  }

  static int parsePaiseOrThrow(String raw) {
    final paise = tryParseToPaise(raw);
    if (paise == null) {
      throw FormatException('Invalid rupee amount: $raw');
    }
    return paise;
  }

  static double toRupees(int amountPaise) => amountPaise / paisePerRupee;

  static int fromRupees(num rupees) => (rupees * paisePerRupee).round();

  static String _groupIndian(String digits) {
    if (digits.length <= 3) return digits;
    final lastThree = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    return '${groups.join(',')},$lastThree';
  }
}
