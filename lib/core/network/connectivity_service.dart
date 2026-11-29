import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';

/// Memantau status koneksi jaringan perangkat (online/offline) secara reaktif.
class ConnectivityService {
  final Connectivity _connectivity;
  final StreamController<bool> _onlineController =
      StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline = true;
  bool _initialized = false;

  ConnectivityService([Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  bool get isOnline => _isOnline;

  Stream<bool> get onlineStream => _onlineController.stream.distinct();

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await checkOnline();
    try {
      _subscription = _connectivity.onConnectivityChanged.listen((results) {
        _updateStatus(_hasNetwork(results));
      });
    } on MissingPluginException {
      // Pada lingkungan unit test tanpa plugin platform, anggap online secara default.
    } on PlatformException {
      // Abaikan bila platform tidak mendukung stream konektivitas.
    }
  }

  Future<bool> checkOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      final online = _hasNetwork(results);
      _updateStatus(online);
      return online;
    } on MissingPluginException {
      _updateStatus(true);
      return true;
    } on PlatformException {
      _updateStatus(true);
      return true;
    }
  }

  bool _hasNetwork(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  void _updateStatus(bool online) {
    if (_isOnline != online) {
      _isOnline = online;
      if (!_onlineController.isClosed) {
        _onlineController.add(online);
      }
    } else if (_onlineController.hasListener && !_onlineController.isClosed) {
      _onlineController.add(online);
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _onlineController.close();
  }
}
