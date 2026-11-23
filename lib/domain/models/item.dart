class Item {
  final String id;
  final String weekId;
  final String name;
  final int amount;
  final DateTime addedAt;

  const Item({
    required this.id,
    required this.weekId,
    required this.name,
    required this.amount,
    required this.addedAt,
  });

  Item copyWith({
    String? id,
    String? weekId,
    String? name,
    int? amount,
    DateTime? addedAt,
  }) {
    return Item(
      id: id ?? this.id,
      weekId: weekId ?? this.weekId,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'weekId': weekId,
        'name': name,
        'amount': amount,
        'addedAt': addedAt.toUtc().toIso8601String(),
      };

  factory Item.fromJson(Map<String, dynamic> json) => Item(
        id: json['id'] as String,
        weekId: json['weekId'] as String,
        name: json['name'] as String,
        amount: json['amount'] as int,
        addedAt: DateTime.parse(json['addedAt'] as String).toUtc(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Item &&
          id == other.id &&
          weekId == other.weekId &&
          name == other.name &&
          amount == other.amount &&
          addedAt == other.addedAt;

  @override
  int get hashCode => Object.hash(id, weekId, name, amount, addedAt);

  @override
  String toString() => 'Item(id: $id, weekId: $weekId, '
      'name: $name, amount: $amount, addedAt: $addedAt)';
}
