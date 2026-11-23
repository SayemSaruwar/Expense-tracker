class Week {
  final String id;
  final String name;
  final DateTime openedAt;
  final DateTime? closedAt;

  const Week({
    required this.id,
    required this.name,
    required this.openedAt,
    this.closedAt,
  });

  bool get isOpen => closedAt == null;

  Week copyWith({
    String? id,
    String? name,
    DateTime? openedAt,
    DateTime? Function()? closedAt,
  }) {
    return Week(
      id: id ?? this.id,
      name: name ?? this.name,
      openedAt: openedAt ?? this.openedAt,
      closedAt: closedAt != null ? closedAt() : this.closedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'openedAt': openedAt.toUtc().toIso8601String(),
        'closedAt': closedAt?.toUtc().toIso8601String(),
      };

  factory Week.fromJson(Map<String, dynamic> json) => Week(
        id: json['id'] as String,
        name: json['name'] as String,
        openedAt: DateTime.parse(json['openedAt'] as String).toUtc(),
        closedAt: json['closedAt'] != null
            ? DateTime.parse(json['closedAt'] as String).toUtc()
            : null,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Week &&
          id == other.id &&
          name == other.name &&
          openedAt == other.openedAt &&
          closedAt == other.closedAt;

  @override
  int get hashCode => Object.hash(id, name, openedAt, closedAt);

  @override
  String toString() => 'Week(id: $id, name: $name, '
      'openedAt: $openedAt, closedAt: $closedAt)';
}
