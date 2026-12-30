import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shows the new recovery codes ONCE. The server keeps only their fingerprints,
/// so they can never be shown again.
class RecoveryCodesScreen extends StatefulWidget {
  final List<String> codes;

  const RecoveryCodesScreen({super.key, required this.codes});

  @override
  State<RecoveryCodesScreen> createState() => _RecoveryCodesScreenState();
}

class _RecoveryCodesScreenState extends State<RecoveryCodesScreen> {
  bool _saved = false;

  Future<void> _copyAll() async {
    await Clipboard.setData(ClipboardData(text: widget.codes.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم النسخ. الصقها في مكان آمن ثم امسحها من الحافظة.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        automaticallyImplyLeading: _saved, // no way back before the user confirms
        title: const Text('أكواد الاسترداد', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF3B2F13),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orangeAccent),
              ),
              child: const Text(
                'احفظ هذه الأكواد الآن. لن تظهر مرة أخرى.\n'
                'كل كود يعمل مرة واحدة، ويُدخل جهازًا جديدًا إلى حسابك من غير موافقة. '
                'من يملكها مع كلمة سرك يدخل حسابك، فلا تصوّرها ولا ترسلها لأحد.',
                style: TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < widget.codes.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text('${i + 1}', style: const TextStyle(color: Colors.white38)),
                    ),
                    Expanded(
                      child: SelectableText(
                        widget.codes[i],
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          letterSpacing: 2,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _copyAll,
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('نسخ كل الأكواد'),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _saved,
              onChanged: (value) => setState(() => _saved = value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'حفظتها في مكان آمن (ورقة أو مدير كلمات سر)',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _saved ? () => Navigator.of(context).pop(true) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text('تم', style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}
