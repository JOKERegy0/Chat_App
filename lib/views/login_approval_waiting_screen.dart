import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';

/// Shown on the NEW phone after the password was accepted: it shows a number and waits
/// until a trusted phone of the account approves (or refuses) this login.
class LoginApprovalWaitingScreen extends StatefulWidget {
  final PendingApproval pending;
  final AuthService authService;

  const LoginApprovalWaitingScreen({
    super.key,
    required this.pending,
    required this.authService,
  });

  @override
  State<LoginApprovalWaitingScreen> createState() => _LoginApprovalWaitingScreenState();
}

class _LoginApprovalWaitingScreenState extends State<LoginApprovalWaitingScreen> {
  Timer? _pollTimer;
  Timer? _clockTimer;
  Duration _left = Duration.zero;
  bool _checking = false;
  bool _finished = false;
  String? _endMessage; // set when the request ended without a login

  @override
  void initState() {
    super.initState();
    _left = _timeLeft();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _check());
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _finished) return;
      final left = _timeLeft();
      setState(() => _left = left);
      if (left == Duration.zero) _check(); // ask the server once more when the time is over
    });
  }

  Duration _timeLeft() {
    final diff = widget.pending.expiresAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  void _stopTimers() {
    _pollTimer?.cancel();
    _clockTimer?.cancel();
  }

  void _end(String message) {
    _finished = true;
    _stopTimers();
    if (mounted) setState(() => _endMessage = message);
  }

  String _messageForStatus(String status) {
    switch (status) {
      case 'rejected':
        return 'رفض صاحب الحساب هذا الطلب من جهازه الموثوق.';
      case 'expired':
        return 'انتهت مهلة الطلب (٥ دقائق). حاول تسجيل الدخول من جديد.';
      case 'cancelled':
        return 'تم إلغاء الطلب (رقم خاطئ عدة مرات، أو يوجد طلب أحدث).';
      case 'used':
        return 'تم استخدام هذا الطلب بالفعل.';
      case 'too_many_devices':
        return 'وصل الحساب للحد الأقصى من الأجهزة (٥). احذف جهازًا قديمًا من هاتف موثوق.';
      default:
        return 'انتهى هذا الطلب.';
    }
  }

  Future<void> _check() async {
    if (_checking || _finished) return;
    _checking = true;
    try {
      final status = await widget.authService.checkApproval(widget.pending);
      if (!mounted || _finished) return;

      if (status == 'pending') return;

      if (status == 'approved') {
        _finished = true;
        _stopTimers();
        // the session is open: the main screen waits below this one
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }

      _end(_messageForStatus(status));
    } on KiuraAuthError catch (e) {
      // a short network problem is tried again; a request that no longer exists is final
      if (e.code == 'not_found') _end(_messageForStatus('expired'));
    } catch (_) {
      // try again at the next tick
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: const Text('الموافقة على الدخول', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _endMessage == null ? _buildWaiting() : _buildEnded(),
        ),
      ),
    );
  }

  Widget _buildWaiting() {
    final minutes = _left.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = _left.inSeconds.remainder(60).toString().padLeft(2, '0');
    final digits = widget.pending.code.split('');

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.phonelink_lock, size: 64, color: Color(0xFF3B82F6)),
        const SizedBox(height: 20),
        const Text(
          'في انتظار موافقة جهازك الموثوق',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        const Text(
          'افتح KIURA على جهازك الموثوق ووافق على الطلب، ثم اكتب هذا الرقم هناك:',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 15),
        ),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            for (final digit in digits)
              Container(
                width: 64,
                height: 80,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF3B82F6)),
                ),
                child: Text(
                  digit,
                  style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          'المهلة المتبقية  $minutes:$seconds',
          textDirection: TextDirection.ltr,
          style: const TextStyle(color: Colors.white54, fontSize: 14),
        ),
        const SizedBox(height: 16),
        const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF3B82F6)),
        ),
        const SizedBox(height: 32),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء', style: TextStyle(color: Colors.white54)),
        ),
      ],
    );
  }

  Widget _buildEnded() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.info_outline, size: 64, color: Colors.orangeAccent),
        const SizedBox(height: 20),
        Text(
          _endMessage ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 17),
        ),
        const SizedBox(height: 28),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF3B82F6),
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 12),
          ),
          child: const Text('رجوع', style: TextStyle(color: Colors.white, fontSize: 16)),
        ),
      ],
    );
  }
}
