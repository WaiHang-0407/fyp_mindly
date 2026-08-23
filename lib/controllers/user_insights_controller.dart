import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_engagement_summary.dart';
import '../models/user_mood_summary.dart';
import '../services/user_insights_service.dart';

class UserInsightsController extends ChangeNotifier {
  UserInsightsController({UserInsightsService? userInsightsService})
    : _userInsightsService = userInsightsService ?? UserInsightsService();

  final UserInsightsService _userInsightsService;

  bool _isLoading = false;
  String? _errorMessage;
  UserEngagementSummary? _engagementSummary;
  UserMoodSummary? _moodSummary;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserEngagementSummary? get engagementSummary => _engagementSummary;
  UserMoodSummary? get moodSummary => _moodSummary;

  Future<void> loadInsights(String patientId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final engagementFuture = _userInsightsService.fetchEngagementSummary(
        patientId,
      );
      final moodFuture = _userInsightsService.fetchMoodSummary(patientId);

      _engagementSummary = await engagementFuture;
      _moodSummary = await moodFuture;
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to load user insights: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to load user insights: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
