class RecurringExpense {
  const RecurringExpense({
    required this.id,
    required this.title,
    required this.amount,
    required this.categoryId,
    required this.nextDue,
    this.note,
    this.active = true,
  });

  final String id;
  final String title;
  final double amount;
  final String categoryId;
  final DateTime nextDue;
  final String? note;
  final bool active;

  RecurringExpense copyWith({DateTime? nextDue, bool? active}) => RecurringExpense(
        id: id,
        title: title,
        amount: amount,
        categoryId: categoryId,
        nextDue: nextDue ?? this.nextDue,
        note: note,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'categoryId': categoryId,
        'nextDue': nextDue.toIso8601String(),
        'note': note,
        'active': active,
      };

  factory RecurringExpense.fromJson(Map<String, dynamic> json) => RecurringExpense(
        id: json['id'] as String,
        title: json['title'] as String,
        amount: (json['amount'] as num).toDouble(),
        categoryId: json['categoryId'] as String,
        nextDue: DateTime.parse(json['nextDue'] as String),
        note: json['note'] as String?,
        active: json['active'] as bool? ?? true,
      );
}
