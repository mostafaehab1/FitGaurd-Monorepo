import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityController extends ChangeNotifier {
  ConnectivityController._();

  static final instance = ConnectivityController._();
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOffline = false;
  bool _initialized = false;

  bool get isOffline => _isOffline;
  bool get initialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      _setResults(await _connectivity.checkConnectivity(), notify: false);
      _subscription = _connectivity.onConnectivityChanged.listen(_setResults);
    } catch (_) {
      _isOffline = false;
    }
  }

  Future<bool> recheck() async {
    try {
      _setResults(await _connectivity.checkConnectivity());
    } catch (_) {
      // A failed platform check must not block an API retry.
    }
    return !_isOffline;
  }

  void _setResults(List<ConnectivityResult> results, {bool notify = true}) {
    final offline =
        results.isEmpty ||
        results.every((result) => result == ConnectivityResult.none);
    if (_isOffline == offline) return;
    _isOffline = offline;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
