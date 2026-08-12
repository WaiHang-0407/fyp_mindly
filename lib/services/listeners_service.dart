import '../models/listener_application.dart';
import '../models/listener_profile.dart';
import '../models/listener_session.dart';
import '../repositories/listeners_repository.dart';

class ListenersService {
  ListenersService({ListenersRepository? listenersRepository})
      : _listenersRepository = listenersRepository ?? ListenersRepository();

  final ListenersRepository _listenersRepository;

  Future<List<ListenerProfile>> fetchListeners() {
    return _listenersRepository.fetchListeners();
  }

  Future<List<ListenerSession>> fetchListenerSessions(String listenerId) {
    return _listenersRepository.fetchListenerSessions(listenerId);
  }

  Future<List<ListenerApplication>> fetchApplications() {
    return _listenersRepository.fetchApplications();
  }

  Future<void> approveApplication(String applicationId) {
    return _listenersRepository.approveApplication(applicationId);
  }

  Future<void> deactivateListener({
    required String listenerId,
    required String reason,
  }) {
    return _listenersRepository.deactivateListener(
      listenerId: listenerId,
      reason: reason,
    );
  }

  Future<void> reactivateListener(String listenerId) {
    return _listenersRepository.reactivateListener(listenerId);
  }

  Future<void> rejectApplication({
    required String applicationId,
    required String reason,
  }) {
    return _listenersRepository.rejectApplication(
      applicationId: applicationId,
      reason: reason,
    );
  }
}
