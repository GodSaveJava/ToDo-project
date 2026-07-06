class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.createdAt,
    this.isDone = false,
    this.doneAt,
    this.kind = TaskKind.mainline,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final bool isDone;
  final DateTime? doneAt;
  final TaskKind kind;

  TaskItem copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    bool? isDone,
    DateTime? doneAt,
    TaskKind? kind,
    bool clearDoneAt = false,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      isDone: isDone ?? this.isDone,
      doneAt: clearDoneAt ? null : doneAt ?? this.doneAt,
      kind: kind ?? this.kind,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'isDone': isDone,
        'doneAt': doneAt?.toIso8601String(),
        'kind': kind.name,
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
      kind: json['kind'] != null
          ? TaskKind.values.byName(json['kind'] as String)
          : TaskKind.mainline,
    );
  }
}

enum TaskKind { mainline, bait, recovery }

class TaskSuggestion {
  const TaskSuggestion({required this.title, required this.kind});

  final String title;
  final TaskKind kind;

  TaskItem toTaskItem() {
    return TaskItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      createdAt: DateTime.now(),
      kind: kind,
    );
  }
}
