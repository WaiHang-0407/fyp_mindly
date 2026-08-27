import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_feedback.dart';
import '../services/feedback_service.dart';

class FeedbackController extends ChangeNotifier {
  FeedbackController({FeedbackService? feedbackService})
    : _feedbackService = feedbackService ?? FeedbackService();

  final FeedbackService _feedbackService;

  List<AppFeedback> _feedback = const [];
  bool _isLoading = false;
  String? _errorMessage;

  List<AppFeedback> get feedback => _feedback;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadFeedback() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _feedback = await _feedbackService.fetchFeedback();
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to load feedback: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to load feedback: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
