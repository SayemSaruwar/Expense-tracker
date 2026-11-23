import 'week.dart';

class WeekSummary {
  final Week week;
  final int total;
  final int itemCount;

  const WeekSummary({
    required this.week,
    required this.total,
    required this.itemCount,
  });

  Map<String, dynamic> toJson() => {
        'week': week.toJson(),
        'total': total,
        'itemCount': itemCount,
      };

  factory WeekSummary.fromJson(Map<String, dynamic> json) => WeekSummary(
        week: Week.fromJson(json['week'] as Map<String, dynamic>),
        total: json['total'] as int,
        itemCount: json['itemCount'] as int,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WeekSummary &&
          week == other.week &&
          total == other.total &&
          itemCount == other.itemCount;

  @override
  int get hashCode => Object.hash(week, total, itemCount);

  @override
  String toString() =>
      'WeekSummary(week: $week, total: $total, itemCount: $itemCount)';
}
