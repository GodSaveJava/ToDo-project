class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.createdAt,
    this.isDone = false,
    this.doneAt,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final bool isDone;
  final DateTime? doneAt;

  TaskItem copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    bool? isDone,
    DateTime? doneAt,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      isDone: isDone ?? this.isDone,
      doneAt: doneAt ?? this.doneAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'isDone': isDone,
        'doneAt': doneAt?.toIso8601String(),
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    return TaskItem(
      id: json['id'] as String,
      title: json['title'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      isDone: json['isDone'] as bool? ?? false,
      doneAt: json['doneAt'] != null
          ? DateTime.parse(json['doneAt'] as String)
          : null,
    );
  }
}
