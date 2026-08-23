import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/listener_application.dart';
import '../models/listener_profile.dart';
import '../models/listener_session.dart';
import '../services/admin_activity_logs_service.dart';
import '../services/listeners_service.dart';
import '../services/notifications_service.dart';

enum ListenerSortOption { alphabetical, reviews, newest, oldest }

class ListenersController extends ChangeNotifier {
  ListenersController({
    ListenersService? listenersService,
    AdminActivityLogsService? adminActivityLogsService,
    NotificationsService? notificationsService,
  }) : _listenersService = listenersService ?? ListenersService(),
       _adminActivityLogsService =
           adminActivityLogsService ?? AdminActivityLogsService(),
       _notificationsService = notificationsService ?? NotificationsService();

  final ListenersService _listenersService;
  final AdminActivityLogsService _adminActivityLogsService;
  final NotificationsService _notificationsService;

  bool _isLoadingListeners = false;
  bool _isLoadingApplications = false;
  bool _isLoadingSessions = false;
  bool _isReviewing = false;
  bool _isUpdatingListenerStatus = false;
  String? _listenersErrorMessage;
  String? _applicationsErrorMessage;
  String? _sessionsErrorMessage;
  List<ListenerProfile> _listeners = const [];
  List<ListenerApplication> _applications = const [];
  List<ListenerSession> _selectedSessions = const [];
  String? _sessionsLoadedForListenerId;
  String _listenerSearchQuery = '';
  ListenerSortOption _listenerSort = ListenerSortOption.alphabetical;
  int _sessionsRequestId = 0;

  bool get isLoadingListeners => _isLoadingListeners;
  bool get isLoadingApplications => _isLoadingApplications;
  bool get isLoadingSessions => _isLoadingSessions;
  bool get isReviewing => _isReviewing;
  bool get isUpdatingListenerStatus => _isUpdatingListenerStatus;
  String? get listenersErrorMessage => _listenersErrorMessage;
  String? get applicationsErrorMessage => _applicationsErrorMessage;
  String? get sessionsErrorMessage => _sessionsErrorMessage;
  List<ListenerProfile> get listeners => _listeners;
  List<ListenerApplication> get applications => _applications;
  List<ListenerSession> get selectedSessions => _selectedSessions;
  String? get sessionsLoadedForListenerId => _sessionsLoadedForListenerId;
  String get listenerSearchQuery => _listenerSearchQuery;
  ListenerSortOption get listenerSort => _listenerSort;

  int get pendingApplicationCount =>
      _applications.where((application) => application.isPending).length;
  int get approvedApplicationCount =>
      _applications.where((application) => application.isApproved).length;
  int get rejectedApplicationCount =>
      _applications.where((application) => application.isRejected).length;

  List<ListenerProfile> get filteredListeners {
    final query = _listenerSearchQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? List<ListenerProfile>.from(_listeners)
        : _listeners.where((listener) {
            return [
              listener.displayName,
              listener.shortId,
              listener.status,
              listener.bio ?? '',
            ].join(' ').toLowerCase().contains(query);
          }).toList();

    filtered.sort((a, b) {
      switch (_listenerSort) {
        case ListenerSortOption.alphabetical:
          return a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          );
        case ListenerSortOption.reviews:
          final ratingA = a.rating;
          final ratingB = b.rating;
          if (ratingA == null && ratingB == null) return 0;
          if (ratingA == null) return 1;
          if (ratingB == null) return -1;
          return ratingB.compareTo(ratingA);
        case ListenerSortOption.newest:
          return _compareDateDesc(a.createdAt, b.createdAt);
        case ListenerSortOption.oldest:
          return _compareDateAsc(a.createdAt, b.createdAt);
      }
    });

    return filtered;
  }

  void updateListenerSearchQuery(String value) {
    _listenerSearchQuery = value;
    notifyListeners();
  }

  void updateListenerSort(ListenerSortOption value) {
    _listenerSort = value;
    notifyListeners();
  }

  int _compareDateDesc(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return b.compareTo(a);
  }

  int _compareDateAsc(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  Future<void> loadListeners() async {
    _isLoadingListeners = true;
    _listenersErrorMessage = null;
    notifyListeners();

    try {
      _listeners = await _listenersService.fetchListeners();
    } catch (error) {
      debugPrint('Load listeners error: $error');
      _listenersErrorMessage = 'Unable to load listeners. ($error)';
    } finally {
      _isLoadingListeners = false;
      notifyListeners();
    }
  }

  Future<void> loadApplications() async {
    _isLoadingApplications = true;
    _applicationsErrorMessage = null;
    notifyListeners();

    try {
      _applications = await _listenersService.fetchApplications();
    } catch (error) {
      debugPrint('Load listener applications error: $error');
      _applicationsErrorMessage =
          'Unable to load listener applications. ($error)';
    } finally {
      _isLoadingApplications = false;
      notifyListeners();
    }
  }

  Future<void> loadListenerSessions(String listenerId) async {
    final requestId = ++_sessionsRequestId;
    _isLoadingSessions = true;
    _sessionsErrorMessage = null;
    notifyListeners();

    try {
      final sessions = await _listenersService.fetchListenerSessions(
        listenerId,
      );
      if (requestId != _sessionsRequestId) {
        // A newer request (e.g. the admin selected a different listener
        // while this one was in flight) has already superseded this call.
        return;
      }
      _selectedSessions = sessions;
      _sessionsLoadedForListenerId = listenerId;
    } catch (error) {
      if (requestId != _sessionsRequestId) {
        return;
      }
      debugPrint('Load listener sessions error: $error');
      _sessionsErrorMessage = 'Unable to load session history. ($error)';
      _selectedSessions = const [];
    } finally {
      if (requestId == _sessionsRequestId) {
        _isLoadingSessions = false;
        notifyListeners();
      }
    }
  }

  void clearSelectedSessions() {
    _selectedSessions = const [];
    _sessionsLoadedForListenerId = null;
    _sessionsErrorMessage = null;
    notifyListeners();
  }

  Future<bool> approveApplication(ListenerApplication application) async {
    _isReviewing = true;
    _applicationsErrorMessage = null;
    notifyListeners();

    try {
      await _listenersService.approveApplication(application.id);
      await _adminActivityLogsService.log(
        action: 'listener_application_approved',
        targetType: 'listener_application',
        targetId: application.id,
      );
      await loadApplications();
      return true;
    } catch (error) {
      debugPrint('Approve listener application error: $error');
      _applicationsErrorMessage =
          'Unable to approve this application. ($error)';
      return false;
    } finally {
      _isReviewing = false;
      notifyListeners();
    }
  }

  Future<bool> rejectApplication({
    required ListenerApplication application,
    required String reason,
  }) async {
    _isReviewing = true;
    _applicationsErrorMessage = null;
    notifyListeners();

    try {
      await _listenersService.rejectApplication(
        applicationId: application.id,
        reason: reason,
      );
      await _adminActivityLogsService.log(
        action: 'listener_application_rejected',
        targetType: 'listener_application',
        targetId: application.id,
      );
      await loadApplications();
      return true;
    } catch (error) {
      debugPrint('Reject listener application error: $error');
      _applicationsErrorMessage = 'Unable to reject this application. ($error)';
      return false;
    } finally {
      _isReviewing = false;
      notifyListeners();
    }
  }

  Future<bool> deactivateListener({
    required ListenerProfile listener,
    required String reason,
  }) async {
    _isUpdatingListenerStatus = true;
    _listenersErrorMessage = null;
    notifyListeners();

    try {
      await _listenersService.deactivateListener(
        listenerId: listener.id,
        reason: reason,
      );

      // The core state change already committed on the server at this
      // point - reflect it locally right away instead of making the admin
      // wait on a full reload (list + patients + session-stats queries)
      // before the UI shows anything.
      final deactivatedAt = DateTime.now();
      _patchListenerLocally(
        listener.copyWithStatus(
          status: 'suspended',
          deactivatedReason: reason,
          deactivatedAt: deactivatedAt,
        ),
      );

      await Future.wait([
        _adminActivityLogsService.log(
          action: 'listener_deactivated',
          targetType: 'listener',
          targetId: listener.id,
        ),
        _notificationsService.sendToUsers(
          userIds: [listener.userId],
          title: 'Your listener status has changed',
          body:
              'Your listener privileges have been deactivated. Reason: $reason',
        ),
      ]);

      unawaited(loadListeners());
      return true;
    } catch (error) {
      debugPrint('Deactivate listener error: $error');
      _listenersErrorMessage = 'Unable to deactivate this listener. ($error)';
      return false;
    } finally {
      _isUpdatingListenerStatus = false;
      notifyListeners();
    }
  }

  Future<bool> reactivateListener(ListenerProfile listener) async {
    _isUpdatingListenerStatus = true;
    _listenersErrorMessage = null;
    notifyListeners();

    try {
      await _listenersService.reactivateListener(listener.id);

      _patchListenerLocally(listener.copyWithStatus(status: 'available'));

      await Future.wait([
        _adminActivityLogsService.log(
          action: 'listener_reactivated',
          targetType: 'listener',
          targetId: listener.id,
        ),
        _notificationsService.sendToUsers(
          userIds: [listener.userId],
          title: 'Your listener status has changed',
          body:
              'Your listener privileges have been restored. You can resume '
              'accepting sessions.',
        ),
      ]);

      unawaited(loadListeners());
      return true;
    } catch (error) {
      debugPrint('Reactivate listener error: $error');
      _listenersErrorMessage = 'Unable to reactivate this listener. ($error)';
      return false;
    } finally {
      _isUpdatingListenerStatus = false;
      notifyListeners();
    }
  }

  void _patchListenerLocally(ListenerProfile updated) {
    _listeners = [
      for (final existing in _listeners)
        if (existing.id == updated.id) updated else existing,
    ];
    notifyListeners();
  }
}
