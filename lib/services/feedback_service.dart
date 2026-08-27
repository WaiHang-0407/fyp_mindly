import '../models/app_feedback.dart';
import '../repositories/feedback_repository.dart';

class FeedbackService {
  FeedbackService({FeedbackRepository? feedbackRepository})
    : _feedbackRepository = feedbackRepository ?? FeedbackRepository();

  final FeedbackRepository _feedbackRepository;

  Future<List<AppFeedback>> fetchFeedback() {
    return _feedbackRepository.fetchFeedback();
  }
}
