import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The phone's own key (kept inside Android's secure hardware), its registration as a device
/// of the logged-in account, and the signed proofs used for login and login approval.
class DeviceService {
  static const MethodChannel _channel = MethodChannel('com.kiura.secure/device');
  static const String _functionName = 'kiura-device';

  static bool _registeredThisRun = false;

  /// True once the server confirmed that this phone is a trusted phone of the logged-in account.
  static bool isTrusted = false;

  /// Public part of the phone's key (base64). The private part never leaves the phone.
  static Future<String> publicKey() async {
    final key = await _channel.invokeMethod<String>('getPublicKey');
    if (key == null || key.isEmpty) throw StateError('device key is not available');
    return key;
  }

  /// Signs a text with the phone's private key.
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

  /// What a phone sends together with its login: its public key, the time, and a signature
  /// over "login:<time>:<username>". The server uses it to recognise the phone.
  /// Returns an empty map when this phone cannot sign (the server then decides).
  static Future<Map<String, dynamic>> loginProof(String identifier) async {
    try {
      final key = await publicKey();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final signature = await sign('login:$ts:${identifier.toLowerCase()}');
      return {
        'device_public_key': key,
        'device_ts': ts,
        'device_signature': signature,
        'device_name': await deviceModel(),
      };
    } catch (_) {
      return {};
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
      if (response.status == 200) {
        _registeredThisRun = true;
        isTrusted = true;
      }
    } on FunctionException {
      // 403 "approval_required": this phone is not (yet) a trusted phone of the account
      isTrusted = false;
    } catch (_) {
      // try again at the next app start
    }
  }

  /// A trusted phone approves a login of a new phone. Returns null when it worked,
  /// or the server's error code ("wrong_code:2" carries the attempts left).
  static Future<String?> approveLogin({required String requestId, required String code}) async {
    try {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final key = await publicKey();
      final signature = await sign('approve:$requestId:$code:$ts');
      return await _callDevice({
        'action': 'approve_login',
        'request_id': requestId,
        'code': code,
        'device_public_key': key,
        'ts': ts,
        'signature': signature,
      });
    } on PlatformException {
      return 'no_key';
    } catch (_) {
      return 'unknown';
    }
  }

  /// A trusted phone refuses a login of a new phone. Returns null when it worked.
  static Future<String?> rejectLogin(String requestId) async {
    try {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final key = await publicKey();
      final signature = await sign('reject:$requestId:$ts');
      return await _callDevice({
        'action': 'reject_login',
        'request_id': requestId,
        'device_public_key': key,
        'ts': ts,
        'signature': signature,
      });
    } on PlatformException {
      return 'no_key';
    } catch (_) {
      return 'unknown';
    }
  }

  static Future<String?> _callDevice(Map<String, dynamic> body) async {
    try {
      await Supabase.instance.client.functions.invoke(_functionName, body: body);
      return null;
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] is String) {
        final code = details['error'] as String;
        final left = details['attempts_left'];
        return left == null ? code : '$code:$left';
      }
      return 'unknown';
    } catch (_) {
      return 'network';
    }
  }

  /// Called when the user logs out, so the next account registers this phone again.
  static void reset() {
    _registeredThisRun = false;
    isTrusted = false;
  }
}
