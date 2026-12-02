/// Represents a single check-in / check-out session stored locally on device.
class TimeEntry {
  const TimeEntry({
    this.id,
    required this.syncId,
    required this.checkedInAt,
    this.checkedOutAt,
    required this.updatedAt,
    this.isDeleted = false,
  });

  final int? id;
  final String syncId;
  final DateTime checkedInAt;
  final DateTime? checkedOutAt;
  final DateTime updatedAt;
  final bool isDeleted;

  /// Whether the user is currently checked in (session still open).
  bool get isActive => !isDeleted && checkedOutAt == null;

  /// Elapsed duration at [reference] (used when the session is still open).
  Duration elapsedAt(DateTime reference) {
    final end = checkedOutAt ?? reference;
    final diff = end.difference(checkedInAt);
    return diff.isNegative ? Duration.zero : diff;
  }

  TimeEntry copyWith({
    int? id,
    String? syncId,
    DateTime? checkedInAt,
    DateTime? checkedOutAt,
    bool clearCheckedOutAt = false,
    DateTime? updatedAt,
    bool? isDeleted,
  }) {
    return TimeEntry(
      id: id ?? this.id,
      syncId: syncId ?? this.syncId,
      checkedInAt: checkedInAt ?? this.checkedInAt,
      checkedOutAt: clearCheckedOutAt
          ? null
          : (checkedOutAt ?? this.checkedOutAt),
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'sync_id': syncId,
      'checked_in_at': checkedInAt.toUtc().millisecondsSinceEpoch,
      'checked_out_at': checkedOutAt?.toUtc().millisecondsSinceEpoch,
      'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory TimeEntry.fromMap(Map<String, Object?> map) {
    final checkedOutMs = map['checked_out_at'] as int?;
    final id = map['id'] as int?;
    final checkedInMs = map['checked_in_at'] as int;
    return TimeEntry(
      id: id,
      syncId: (map['sync_id'] as String?) ?? 'entry_${id ?? checkedInMs}',
      checkedInAt: DateTime.fromMillisecondsSinceEpoch(
        checkedInMs,
        isUtc: true,
      ).toLocal(),
      checkedOutAt: checkedOutMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              checkedOutMs,
              isUtc: true,
            ).toLocal(),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        map['updated_at'] as int,
        isUtc: true,
      ).toLocal(),
      isDeleted: ((map['is_deleted'] as int?) ?? 0) == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'syncId': syncId,
      'checkedInAt': checkedInAt.toUtc().toIso8601String(),
      'checkedOutAt': checkedOutAt?.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'isDeleted': isDeleted,
    };
  }

  factory TimeEntry.fromJson(Map<String, dynamic> json) {
    final outRaw = json['checkedOutAt'] as String?;
    return TimeEntry(
      syncId: json['syncId'] as String,
      checkedInAt: DateTime.parse(json['checkedInAt'] as String).toLocal(),
      checkedOutAt: outRaw == null ? null : DateTime.parse(outRaw).toLocal(),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toLocal(),
      isDeleted: (json['isDeleted'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TimeEntry &&
        other.id == id &&
        other.syncId == syncId &&
        other.checkedInAt == checkedInAt &&
        other.checkedOutAt == checkedOutAt &&
        other.updatedAt == updatedAt &&
        other.isDeleted == isDeleted;
  }

  @override
  int get hashCode =>
      Object.hash(id, syncId, checkedInAt, checkedOutAt, updatedAt, isDeleted);
}
