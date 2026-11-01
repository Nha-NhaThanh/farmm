/// Number and date helpers used by all screens.
class Format {
  /// Shown after amounts. Change to your currency.
  static const String currency = 'VND';

  static String money(num v) {
    final neg = v < 0;
    final abs = v.abs();
    final hasDecimals = (abs - abs.truncate()).abs() > 0.004;
    final parts = abs.toStringAsFixed(hasDecimals ? 2 : 0).split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    return '${neg ? '-' : ''}$whole${parts.length > 1 ? '.${parts[1]}' : ''}';
  }

  static String withCurrency(num v) => '${money(v)} $currency';

  /// 1200.000 -> "1200", 12.5 -> "12.5"
  static String qty(num v) {
    final s = v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
    return s.isEmpty ? '0' : s;
  }

  /// Accepts "12,5" or "12.5". Returns null when not a number.
  static double? parse(String? s) => double.tryParse((s ?? '').trim().replaceAll(',', '.'));

  static String date(DateTime d) => d.toIso8601String().substring(0, 10);
  static String today() => date(DateTime.now());

  /// Default date for a new record while viewing [year]: today if it is in that year, otherwise 1 January.
  static String defaultDateFor(int? year) {
    final now = DateTime.now();
    return (year == null || year == now.year) ? date(now) : date(DateTime(year, 1, 1));
  }
}
