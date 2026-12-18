import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'device_service.dart';

/// A login of a new phone that is waiting for this account's approval.
class PendingLogin {
  final String id;
  final String deviceName;
  final String? country;
  final DateTime createdAt;
  final DateTime expiresAt;

  PendingLogin({
    required this.id,
    required this.deviceName,
    required this.country,
    required this.createdAt,
    required this.expiresAt,
  });
}

/// Looks every few seconds for logins that wait for approval and tells the app once per request.
/// Only a TRUSTED phone of the account looks (the server refuses any approval from another phone).
class LoginApprovalWatcher {
  static final LoginApprovalWatcher instance = LoginApprovalWatcher._();
  LoginApprovalWatcher._();

  final StreamController<PendingLogin> _controller = StreamController<PendingLogin>.broadcast();
  final Set<String> _seen = {};
  Timer? _timer;
  bool _checking = false;

  Stream<PendingLogin> get requests => _controller.stream;

  void start() {
    _timer?.cancel();
    _check();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _check());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _seen.clear();
  }

  Future<void> _check() async {
    if (_checking) return;
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null || !DeviceService.isTrusted) return;

    _checking = true;
    try {
      final rows = await client
          .from('login_requests')
          .select('id, new_device_name, country, created_at, expires_at')
          .eq('status', 'pending')
          .gt('expires_at', DateTime.now().toUtc().toIso8601String())
          .order('created_at');

      for (final row in rows) {
        final id = row['id'] as String;
        if (!_seen.add(id)) continue; // already shown
        _controller.add(PendingLogin(
          id: id,
          deviceName: (row['new_device_name'] as String?) ?? 'جهاز',
          country: row['country'] as String?,
          createdAt: DateTime.tryParse('${row['created_at']}')?.toLocal() ?? DateTime.now(),
          expiresAt: DateTime.tryParse('${row['expires_at']}')?.toLocal() ??
              DateTime.now().add(const Duration(minutes: 5)),
        ));
      }
    } catch (_) {
      // no internet or not allowed right now: try again at the next tick
    } finally {
      _checking = false;
    }
  }
}
