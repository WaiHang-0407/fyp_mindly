import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/dashboard_service.dart';

class DashboardController extends ChangeNotifier {
  DashboardController({DashboardService? dashboardService})
    : _dashboardService = dashboardService ?? DashboardService();

  final DashboardService _dashboardService;

  bool _isLoading = false;
  String? _errorMessage;
  DashboardMetrics? _metrics;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  DashboardMetrics? get metrics => _metrics;

  Future<void> loadMetrics() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _metrics = await _dashboardService.fetchMetrics();
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to load dashboard metrics: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to load dashboard metrics: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
