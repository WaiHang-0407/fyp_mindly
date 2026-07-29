class DailyMood {
  final String? id;
  final String patientId;
  final String mood;
  final DateTime moodDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const DailyMood({
    this.id,
    required this.patientId,
    required this.mood,
    required this.moodDate,
    this.createdAt,
    this.updatedAt,
  });

  factory DailyMood.fromMap(Map<String, dynamic> map) {
    return DailyMood(
      id: map['id']?.toString(),
      patientId: map['patient_id']?.toString() ?? '',
      mood: map['mood']?.toString() ?? '',
      moodDate: DateTime.parse(map['mood_date'].toString()),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'patient_id': patientId,
      'mood': mood,
      'mood_date': _dateKey(moodDate),
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> toUpsertMap() {
    return {
      'patient_id': patientId,
      'mood': mood,
      'mood_date': _dateKey(moodDate),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  static String _dateKey(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}