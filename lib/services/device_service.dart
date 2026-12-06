import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The phone's own key (kept inside Android's secure hardware) and its registration
/// as a device of the logged-in account.
class DeviceService {
  static const MethodChannel _channel = MethodChannel('com.kiura.secure/device');
  static const String _functionName = 'kiura-device';

  static bool _registeredThisRun = false;

  /// Public part of the phone's key (base64). The private part never leaves the phone.
  static Future<String> publicKey() async {
    final key = await _channel.invokeMethod<String>('getPublicKey');
    if (key == null || key.isEmpty) throw StateError('device key is not available');
    return key;
  }

  /// Signs a text with the phone's private key (used by the login approval, phase 2).
  static Future<String> sign(String data) async {
    final signature = await _channel.invokeMethod<String>('sign', {'data': data});
    if (signature == null || signature.isEmpty) throw StateError('could not sign');
    return signature;
  }

  static Future<String> deviceModel() async {
    try {
      return await _channel.invokeMethod<String>('deviceModel') ?? 'جهاز أندرويد';
    } catch (_) {
      return 'جهاز أندرويد';
    }
  }

  /// Registers this phone for the logged-in account (or refreshes it).
  /// Runs once per app start and never throws: chatting must not depend on it.
  static Future<void> registerIfNeeded() async {
    if (_registeredThisRun) return;
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) return;

      final key = await publicKey();
      final model = await deviceModel();
      final response = await client.functions.invoke(
        _functionName,
        body: {'action': 'register', 'public_key': key, 'name': model},
      );
      if (response.status == 200) _registeredThisRun = true;
    } catch (_) {
      // try again at the next app start
    }
  }

  /// Called when the user logs out, so the next account registers this phone again.
  static void reset() {
    _registeredThisRun = false;
  }
}
