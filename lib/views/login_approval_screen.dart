import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/device_service.dart';
import '../services/login_approval_watcher.dart';

/// Shown on a TRUSTED phone when someone tries to log in to the account from a new phone.
/// Step 1: "is this you?"  Step 2: type the number shown on the new phone, then confirm.
class LoginApprovalScreen extends StatefulWidget {
  final PendingLogin request;

  const LoginApprovalScreen({super.key, required this.request});

  @override
  State<LoginApprovalScreen> createState() => _LoginApprovalScreenState();
}

class _LoginApprovalScreenState extends State<LoginApprovalScreen> {
  final TextEditingController _codeController = TextEditingController();
  int _step = 0;
  bool _busy = false;
  String? _error;

  String _messageFor(String error) {
    final parts = error.split(':');
    switch (parts.first) {
      case 'wrong_code':
        final left = parts.length > 1 ? parts[1] : '';
        return left.isEmpty ? 'الرقم غير صحيح.' : 'الرقم غير صحيح. تبقّى $left محاولات.';
      case 'too_many_attempts':
        return 'أخطأت في الرقم عدة مرات، تم إلغاء الطلب.';
      case 'expired':
        return 'انتهت مهلة هذا الطلب.';
      case 'not_pending':
      case 'not_found':
        return 'هذا الطلب لم يعد متاحًا.';
      case 'not_a_trusted_device':
        return 'هذا الجهاز ليس جهازًا موثوقًا لحسابك.';
      case 'bad_signature':
      case 'stale':
      case 'no_key':
        return 'تعذّر توقيع الموافقة. تأكد من ضبط الوقت والتاريخ على الموبايل.';
      case 'same_device':
        return 'لا يمكن الموافقة من نفس الجهاز.';
      case 'network':
        return 'تأكد من الإنترنت وحاول مرة أخرى.';
      default:
        return 'حدث خطأ غير متوقع.';
    }
  }

  void _close(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).pop();
  }

  String _timeText(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _reject() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await DeviceService.rejectLogin(widget.request.id);
    if (!mounted) return;
    if (error == null) {
      _close('تم رفض الطلب.');
    } else {
      setState(() {
        _busy = false;
        _error = _messageFor(error);
      });
    }
  }

  Future<void> _approve() async {
    final code = _codeController.text.trim();
    if (code.length != 2) {
      setState(() => _error = 'اكتب الرقم المكوّن من خانتين.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await DeviceService.approveLogin(requestId: widget.request.id, code: code);
    if (!mounted) return;

    if (error == null) {
      _close('تمت الموافقة. الجهاز الجديد سيدخل حسابك الآن.');
      return;
    }

    const endingErrors = ['too_many_attempts', 'expired', 'not_pending', 'not_found', 'same_device'];
    if (endingErrors.contains(error.split(':').first)) {
      _close(_messageFor(error));
      return;
    }

    setState(() {
      _busy = false;
      _error = _messageFor(error);
      _codeController.clear();
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: const Text('طلب دخول إلى حسابك', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _step == 0 ? _buildQuestion() : _buildCodeEntry(),
        ),
      ),
    );
  }

  Widget _buildQuestion() {
    final request = widget.request;
    final country = request.country;

    return Column(
      children: [
        const SizedBox(height: 8),
        const Icon(Icons.security, size: 64, color: Colors.orangeAccent),
        const SizedBox(height: 16),
        const Text(
          'هل أنت من يحاول الدخول إلى حسابك؟',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('الجهاز: ${request.deviceName}', style: const TextStyle(color: Colors.white, fontSize: 16)),
              const SizedBox(height: 8),
              if (country != null && country.isNotEmpty) ...[
                Text('الدولة: $country', style: const TextStyle(color: Colors.white70, fontSize: 15)),
                const SizedBox(height: 8),
              ],
              Text('الوقت: ${_timeText(request.createdAt)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 15)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'إن لم تكن أنت، اضغط "لا" فورًا. لن يدخل أحد حسابك من دون موافقتك.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54, fontSize: 14),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
        ],
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _busy ? null : () => setState(() => _step = 1),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('نعم، هذا أنا', style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _busy ? null : _reject,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.redAccent),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('لا، ارفض', style: TextStyle(color: Colors.redAccent, fontSize: 16)),
          ),
        ),
      ],
    );
  }

  Widget _buildCodeEntry() {
    return Column(
      children: [
        const SizedBox(height: 8),
        const Icon(Icons.pin, size: 64, color: Color(0xFF3B82F6)),
        const SizedBox(height: 16),
        const Text(
          'اكتب الرقم الظاهر على الجهاز الجديد',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'لو لا يوجد رقم أمامك، فالطلب ليس منك. ارفضه.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54, fontSize: 14),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: 160,
          child: TextField(
            controller: _codeController,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            style: const TextStyle(color: Colors.white, fontSize: 40, letterSpacing: 10),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF1E293B),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
        ],
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _busy ? null : _approve,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('تأكيد الموافقة', style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _busy ? null : _reject,
          child: const Text('رفض الطلب', style: TextStyle(color: Colors.redAccent)),
        ),
      ],
    );
  }
}
