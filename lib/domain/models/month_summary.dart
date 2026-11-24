import 'month.dart';
import 'week_summary.dart';

class MonthSummary {
  final Month month;
  final List<WeekSummary> weeks;

  const MonthSummary({
    required this.month,
    required this.weeks,
  });

  int get total => weeks.fold<int>(0, (sum, w) => sum + w.total);

  int? get perMeal => month.mealCount > 0
      ? (2 * total + month.mealCount) ~/ (2 * month.mealCount)
      : null;

  Map<String, dynamic> toJson() => {
        'month': month.toJson(),
        'weeks': weeks.map((w) => w.toJson()).toList(),
      };

  factory MonthSummary.fromJson(Map<String, dynamic> json) => MonthSummary(
        month: Month.fromJson(json['month'] as Map<String, dynamic>),
        weeks: (json['weeks'] as List<dynamic>)
            .map((w) => WeekSummary.fromJson(w as Map<String, dynamic>))
            .toList(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthSummary &&
          month == other.month &&
          _listEquals(weeks, other.weeks);

  @override
  int get hashCode => Object.hash(month, Object.hashAll(weeks));

  @override
  String toString() =>
      'MonthSummary(month: $month, weeks: $weeks, total: $total, perMeal: $perMeal)';

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
