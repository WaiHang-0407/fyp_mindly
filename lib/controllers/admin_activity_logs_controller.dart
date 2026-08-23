import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/admin_activity_log.dart';
import '../services/admin_activity_logs_service.dart';

class AdminActivityLogsController extends ChangeNotifier {
  AdminActivityLogsController({
    AdminActivityLogsService? adminActivityLogsService,
  }) : _adminActivityLogsService =
           adminActivityLogsService ?? AdminActivityLogsService();

  final AdminActivityLogsService _adminActivityLogsService;

  static const _pageSize = 50;

  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _errorMessage;
  List<AdminActivityLog> _logs = const [];

  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;
  List<AdminActivityLog> get logs => _logs;

  Future<void> loadLogs() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final page = await _adminActivityLogsService.fetchLogs(limit: _pageSize);
      _logs = page;
      _hasMore = page.length == _pageSize;
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to load activity logs: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to load activity logs: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreLogs() async {
    if (_isLoadingMore || !_hasMore) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final page = await _adminActivityLogsService.fetchLogs(
        limit: _pageSize,
        offset: _logs.length,
      );
      _logs = [..._logs, ...page];
      _hasMore = page.length == _pageSize;
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to load more activity logs: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to load more activity logs: $error';
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<AdminActivityLogTargetDetails?> loadTargetDetails(
    AdminActivityLog log,
  ) {
    return _adminActivityLogsService.fetchTargetDetails(log);
  }
}
