// controllers/community_activity_controller.dart
import 'package:flutter/material.dart';
import '../models/community_activity.dart';
import '../repositories/community_activity_table_repository.dart';

class CommunityActivityController extends ChangeNotifier {
  final CommunityActivityRepository _repo = CommunityActivityRepository();
  List<CommunityActivity> activities = [];
  bool isLoading = false;
  String? errorMessage;

  Future<void> loadActivities() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      activities = await _repo.getActivities();
    } catch (e) {
      errorMessage = 'Unable to load community activities.';
      activities = [];
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> register(CommunityActivity activity) async {
    await _repo.register(activity.id);
    _updateActivity(
      activity.id,
      isRegistered: true,
      registeredCount: activity.registeredCount + 1,
    );
  }

  Future<void> cancelRegistration(CommunityActivity activity) async {
    await _repo.cancelRegistration(activity.id);
    _updateActivity(
      activity.id,
      isRegistered: false,
      registeredCount: activity.registeredCount - 1,
    );
  }

  Future<bool> reportActivity(CommunityActivity activity, String reason) async {
    try {
      await _repo.reportActivity(activity.id, reason);
      return true;
    } catch (e) {
      debugPrint('reportActivity error: $e');
      return false;
    }
  }

  Future<void> rateActivity(
    CommunityActivity activity, {
    required int rating,
    String? remark,
  }) async {
    await _repo.rateActivity(activity.id, rating: rating, remark: remark);

    final i = activities.indexWhere((a) => a.id == activity.id);
    if (i != -1) {
      activities[i] = CommunityActivity(
        id: activities[i].id,
        title: activities[i].title,
        description: activities[i].description,
        imageUrl: activities[i].imageUrl,
        eventDate: activities[i].eventDate,
        location: activities[i].location,
        registrationDeadline: activities[i].registrationDeadline,
        maxParticipants: activities[i].maxParticipants,
        registeredCount: activities[i].registeredCount,
        isDeleted: activities[i].isDeleted,
        isArchived: activities[i].isArchived,
        isRegistered: activities[i].isRegistered,
        userRating: rating,
        userRemark: remark,
        createdBy: activities[i].createdBy,
        createdAt: activities[i].createdAt,
      );
      notifyListeners();
    }
  }

  void _updateActivity(String id, {bool? isRegistered, int? registeredCount}) {
    final i = activities.indexWhere((a) => a.id == id);
    if (i != -1) {
      activities[i] = activities[i].copyWith(
        isRegistered: isRegistered,
        registeredCount: registeredCount,
      );
      notifyListeners();
    }
  }
}
