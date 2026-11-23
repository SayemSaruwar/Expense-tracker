String formatMoney(int amountInSmallestUnit) {
  final isNegative = amountInSmallestUnit < 0;
  final abs = amountInSmallestUnit.abs();
  final major = abs ~/ 100;
  final minor = abs % 100;
  final sign = isNegative ? '-' : '';
  return '$sign$major.${minor.toString().padLeft(2, '0')}';
}

int? parseMoney(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  final normalized = trimmed.replaceAll(',', '.');
  final value = double.tryParse(normalized);
  if (value == null || value.isNaN || value.isInfinite) return null;

  return (value * 100).round();
}
