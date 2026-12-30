import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/device_service.dart';
import 'recovery_codes_screen.dart';

/// "الأمان وأجهزتي": the phones of the account, recovery codes, and ending other sessions.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  bool _loading = true;
  bool _busy = false;
  String? _loadError;
  List<Map<String, dynamic>> _devices = [];
  int _codesLeft = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final client = Supabase.instance.client;
      final devices = await client
          .from('devices')
          .select('id, name, trusted, created_at, last_seen_at')
          .filter('revoked_at', 'is', 'null')
          .order('last_seen_at', ascending: false);
      final codes = await client.from('recovery_codes').select('id').filter('used_at', 'is', 'null');

      if (!mounted) return;
      setState(() {
        _devices = devices.map((d) => Map<String, dynamic>.from(d)).toList();
        _codesLeft = codes.length;
        _loading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'تعذّر تحميل البيانات. تأكد من الإنترنت.';
      });
    }
  }

  String _messageFor(String code) {
    switch (code) {
      case 'last_device':
        return 'هذا آخر جهاز موثوق ولا توجد أكواد استرداد. أنشئ أكواد أولًا.';
      case 'not_a_trusted_device':
        return 'هذا الجهاز ليس موثوقًا لحسابك بعد.';
      case 'bad_signature':
      case 'stale':
      case 'no_key':
        return 'تعذّر توقيع العملية. تأكد من ضبط الوقت والتاريخ.';
      case 'not_found':
        return 'الجهاز غير موجود (ربما أُزيل بالفعل).';
      case 'network':
        return 'تأكد من الإنترنت وحاول مرة أخرى.';
      default:
        return 'حدث خطأ غير متوقع.';
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(body, style: const TextStyle(color: Colors.white70, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes, style: const TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _removeDevice(Map<String, dynamic> device) async {
    final id = device['id'] as String;
    final isCurrent = id == DeviceService.currentDeviceId;
    final ok = await _confirm(
      'إزالة الجهاز؟',
      isCurrent
          ? 'هذا هو الجهاز الذي معك الآن. لو أزلته ستحتاج موافقة أو كود استرداد عند الدخول من جديد.'
          : 'سيُزال الجهاز "${device['name']}" من حسابك. لو كان الجهاز مفقودًا اضغط بعدها "الخروج من كل الأجهزة الأخرى".',
      'إزالة',
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    final result = await DeviceService.revokeDevice(id);
    if (!mounted) return;
    setState(() => _busy = false);

    if (result.ok) {
      _snack('تمت إزالة الجهاز.');
      await _load();
    } else {
      _snack(_messageFor(result.error ?? 'unknown'));
    }
  }

  Future<void> _generateCodes() async {
    final ok = await _confirm(
      'إنشاء أكواد جديدة؟',
      'الأكواد القديمة (إن وُجدت) ستتوقف عن العمل. الأكواد الجديدة تظهر مرة واحدة فقط، فاحفظها.',
      'إنشاء',
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    final result = await DeviceService.generateRecoveryCodes();
    if (!mounted) return;
    setState(() => _busy = false);

    if (!result.ok) {
      _snack(_messageFor(result.error ?? 'unknown'));
      return;
    }
    final codes = (result.data['codes'] as List?)?.map((c) => '$c').toList() ?? <String>[];
    if (codes.isEmpty) {
      _snack('حدث خطأ غير متوقع.');
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => RecoveryCodesScreen(codes: codes)),
    );
    if (mounted) await _load();
  }

  Future<void> _signOutOthers() async {
    final ok = await _confirm(
      'الخروج من كل الأجهزة الأخرى؟',
      'كل الأجهزة الأخرى ستفقد جلستها وتحتاج دخولًا جديدًا. استخدمها لو سُرق موبايل أو ضاع.',
      'اخرج',
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    final result = await DeviceService.signOutOthers();
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(result.ok ? 'تم إنهاء الجلسات الأخرى.' : _messageFor(result.error ?? 'unknown'));
  }

  String _fmt(dynamic value) {
    final t = DateTime.tryParse('$value')?.toLocal();
    if (t == null) return '—';
    final two = (int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canAct = DeviceService.isTrusted && !_busy;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: const Text('الأمان وأجهزتي', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF3B82F6)))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_loadError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_loadError!, style: const TextStyle(color: Colors.redAccent)),
                    ),
                  if (!DeviceService.isTrusted)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B2F13),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'هذا الجهاز ليس موثوقًا بعد، فالتعديلات متوقفة. ادخل بموافقة من جهاز موثوق أو بكود استرداد.',
                        style: TextStyle(color: Colors.white, fontSize: 13, height: 1.5),
                      ),
                    ),
                  _card(
                    title: 'أجهزتي (${_devices.length})',
                    children: [
                      if (_devices.isEmpty)
                        const Text('لا توجد أجهزة.', style: TextStyle(color: Colors.white54)),
                      for (final device in _devices)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            device['id'] == DeviceService.currentDeviceId ? Icons.smartphone : Icons.devices_other,
                            color: device['id'] == DeviceService.currentDeviceId
                                ? const Color(0xFF22C55E)
                                : Colors.white54,
                          ),
                          title: Text('${device['name']}', style: const TextStyle(color: Colors.white)),
                          subtitle: Text(
                            'آخر ظهور: ${_fmt(device['last_seen_at'])}'
                            '${device['id'] == DeviceService.currentDeviceId ? '  •  هذا الجهاز' : ''}',
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            tooltip: 'إزالة',
                            onPressed: canAct ? () => _removeDevice(device) : null,
                          ),
                        ),
                    ],
                  ),
                  _card(
                    title: 'أكواد الاسترداد',
                    children: [
                      Text(
                        'المتبقي: $_codesLeft',
                        style: TextStyle(
                          color: _codesLeft == 0 ? Colors.orangeAccent : const Color(0xFF22C55E),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'لو ضاع جهازك الوحيد، كود منها يُدخل جهازًا جديدًا. من غيرها قد يضيع حسابك للأبد. '
                        'وإن اخترت ألا تنشئها فالمسؤولية عليك.',
                        style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: canAct ? _generateCodes : null,
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF3B82F6)),
                          child: Text(
                            _codesLeft == 0 ? 'إنشاء أكواد الاسترداد' : 'إنشاء أكواد جديدة (تلغي القديمة)',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  _card(
                    title: 'الجلسات',
                    children: [
                      const Text(
                        'لو سُرق موبايل أو ضاع، أنهِ كل الجلسات الأخرى.',
                        style: TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: canAct ? _signOutOthers : null,
                          style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.redAccent)),
                          child: const Text(
                            'الخروج من كل الأجهزة الأخرى',
                            style: TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Center(child: CircularProgressIndicator(color: Color(0xFF3B82F6))),
                    ),
                ],
              ),
      ),
    );
  }
}
