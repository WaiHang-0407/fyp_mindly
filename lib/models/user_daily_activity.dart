import 'daily_activity.dart';

class UserDailyActivity {
  final String id;
  final DailyActivity activity;
  final bool isCompleted;

  const UserDailyActivity({
    required this.id,
    required this.activity,
    required this.isCompleted,
  });

  factory UserDailyActivity.fromMap(Map<String, dynamic> map) {
    return UserDailyActivity(
      id: map['id'].toString(),
      activity: DailyActivity.fromMap(
        Map<String, dynamic>.from(map['daily_activities'] as Map),
      ),
      isCompleted: map['is_completed'] == true,
    );
  }

  UserDailyActivity copyWith({bool? isCompleted}) {
    return UserDailyActivity(
      id: id,
      activity: activity,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}
