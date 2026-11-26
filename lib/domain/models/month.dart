class Month {
  final String id;
  final String name;
  final int? mealCount;
  final DateTime closedAt;

  const Month({
    required this.id,
    required this.name,
    this.mealCount,
    required this.closedAt,
  });

  Month copyWith({
    String? id,
    String? name,
    int? Function()? mealCount,
    DateTime? closedAt,
  }) {
    return Month(
      id: id ?? this.id,
      name: name ?? this.name,
      mealCount: mealCount != null ? mealCount() : this.mealCount,
      closedAt: closedAt ?? this.closedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mealCount': mealCount,
        'closedAt': closedAt.toUtc().toIso8601String(),
      };

  factory Month.fromJson(Map<String, dynamic> json) => Month(
        id: json['id'] as String,
        name: json['name'] as String,
        mealCount: json['mealCount'] as int?,
        closedAt: DateTime.parse(json['closedAt'] as String).toUtc(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Month &&
          id == other.id &&
          name == other.name &&
          mealCount == other.mealCount &&
          closedAt == other.closedAt;

  @override
  int get hashCode => Object.hash(id, name, mealCount, closedAt);

  @override
  String toString() =>
      'Month(id: $id, name: $name, mealCount: $mealCount, closedAt: $closedAt)';
}
