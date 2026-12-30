import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'login_approval_waiting_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  bool _isLoginMode = true; 
  String _selectedMethod = 'username';

  final _usernameController = TextEditingController();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _recoveryController = TextEditingController();
  bool _showRecovery = false;

  bool _isLoading = false;

  final AuthService _authService = AuthService();

  void _showMessage(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: color),
    );
  }

  Future<void> _handleSubmit() async {
    setState(() => _isLoading = true);
    try {
      final password = _passwordController.text.trim();
      final username = _usernameController.text.trim();
      final identifier = _identifierController.text.trim();

      if (_isLoginMode) {
        // --- وضع تسجيل الدخول: الخادم يبحث عن الحساب المناسب ---
        if (identifier.isEmpty || password.isEmpty) {
          throw 'أدخل اسم المستخدم أو البريد وكلمة المرور.';
        }
        final result = await _authService.signIn(
          identifier: identifier,
          password: password,
          recoveryCode: _showRecovery ? _recoveryController.text : null,
        );
        final waiting = result.pending;
        if (waiting != null && mounted) {
          // a phone the account does not know yet: wait for a trusted phone to approve
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LoginApprovalWaitingScreen(pending: waiting, authService: _authService),
            ),
          );
        }
      } else if (_selectedMethod == 'email') {
        // --- إنشاء حساب ببريد حقيقي (يحتاج تأكيد البريد) ---
        if (!identifier.contains('@')) {
          throw 'يرجى إدخال بريد إلكتروني صحيح وصالح.';
        }
        final needsConfirmation = await _authService.signUpWithEmail(
          email: identifier,
          password: password,
          username: username,
        );
        if (mounted) {
          _showMessage(
            needsConfirmation
                ? 'تم إنشاء الحساب! افتح بريدك واضغط رابط التأكيد ثم سجّل الدخول.'
                : 'تم إنشاء الحساب بنجاح! 🎉',
            Colors.green,
          );
          if (needsConfirmation) setState(() => _isLoginMode = true);
        }
      } else {
        // --- إنشاء حساب باسم مستخدم فقط ---
        await _authService.signUpWithUsername(username: username, password: password);
        if (mounted) _showMessage('تم إنشاء الحساب بنجاح! 🎉', Colors.green);
      }
    } catch (e) {
      if (mounted) _showMessage('خطأ: $e', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleFacebookLogin() async {
    setState(() => _isLoading = true);
    try {
      // يمكنك تفعيل تسجيل فيسبوك لاحقاً عبر Supabase Auth
      throw 'تسجيل الدخول فيسبوك قيد التجهيز';
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ فيسبوك: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _identifierController.dispose();
    _passwordController.dispose();
    _recoveryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF090D16)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'KIURA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isLoginMode ? 'مرحباً بك مجدداً في عالم المحادثات الآمنة' : 'انضم إلينا وابدأ التواصل بلا حدود',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                  const SizedBox(height: 32),

                  // كبسولة الزجاج السائل الكبرى
                  ClipRRect(
                    borderRadius: BorderRadius.circular(36),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(36),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.18),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.4),
                              blurRadius: 25,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!_isLoginMode) ...[
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.1),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    _buildLiquidTab('يوزرنيم', Icons.alternate_email_rounded, 'username'),
                                    _buildLiquidTab('إيميل', Icons.mark_email_unread_rounded, 'email'),
                                    _buildLiquidTab('هاتف', Icons.phone_iphone_rounded, 'phone'),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],

                            if (!_isLoginMode && _selectedMethod != 'phone') ...[
                              _buildLiquidTextField(
                                controller: _usernameController,
                                label: 'اسم المستخدم (Username)',
                                icon: Icons.alternate_email_rounded,
                              ),
                              const SizedBox(height: 16),
                            ] else if (!_isLoginMode && _selectedMethod == 'phone') ...[
                              _buildLiquidTextField(
                                controller: _usernameController,
                                label: 'اسم المستخدم (اختياري)',
                                icon: Icons.person_outline_rounded,
                              ),
                              const SizedBox(height: 16),
                            ],

                            if (_isLoginMode || _selectedMethod == 'email') ...[
                            _buildLiquidTextField(
                              controller: _identifierController,
                              label: _isLoginMode 
                                  ? 'اسم المستخدم أو البريد أو الهاتف' 
                                  : (_selectedMethod == 'email' ? 'البريد الإلكتروني الحقيقي' : (_selectedMethod == 'phone' ? 'رقم الهاتف' : 'اسم المستخدم الفريد')),
                              icon: _isLoginMode 
                                  ? Icons.fingerprint_rounded 
                                  : (_selectedMethod == 'email' ? Icons.email_outlined : (_selectedMethod == 'phone' ? Icons.phone_outlined : Icons.alternate_email_rounded)),
                            ),
                            const SizedBox(height: 16),
                            ],

                            _buildLiquidTextField(
                              controller: _passwordController,
                              label: 'كلمة المرور الآمنة',
                              icon: Icons.lock_outline_rounded,
                              isPassword: true,
                            ),
                            if (_isLoginMode) ...[
                              const SizedBox(height: 4),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton(
                                  onPressed: () => setState(() => _showRecovery = !_showRecovery),
                                  child: Text(
                                    _showRecovery ? 'إخفاء كود الاسترداد' : 'جهازي الموثوق مش معايا: عندي كود استرداد',
                                    style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 12),
                                  ),
                                ),
                              ),
                              if (_showRecovery) ...[
                                _buildLiquidTextField(
                                  controller: _recoveryController,
                                  label: 'كود الاسترداد (XXXX-XXXX-XXXX)',
                                  icon: Icons.vpn_key_outlined,
                                ),
                                const SizedBox(height: 8),
                              ],
                            ],
                            const SizedBox(height: 28),

                            // زر التنفيذ السائل المتدرج
                            Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF0284C7), Color(0xFF38BDF8)],
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF0284C7).withOpacity(0.5),
                                    blurRadius: 15,
                                    offset: const Offset(0, 6),
                                  )
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleSubmit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : Text(
                                        _isLoginMode ? 'تسجيل الدخول' : 'إنشاء الحساب الآن',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    children: [
                      const Expanded(child: Divider(color: Colors.white24)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text('أو المتابعة السريعة', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      ),
                      const Expanded(child: Divider(color: Colors.white24)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: OutlinedButton.icon(
                        onPressed: _isLoading ? null : _handleFacebookLogin,
                        icon: const Icon(Icons.facebook_rounded, color: Color(0xFF60A5FA)),
                        label: const Text('المتابعة باستخدام فيسبوك', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: Colors.white.withOpacity(0.05),
                          side: BorderSide(color: Colors.white.withOpacity(0.15)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _isLoginMode ? 'ليس لديك حساب في Kiura؟' : 'لديك حساب بالفعل؟',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _isLoginMode = !_isLoginMode;
                          });
                        },
                        child: Text(
                          _isLoginMode ? 'انضم الآن' : 'تسجيل الدخول',
                          style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiquidTab(String title, IconData icon, String method) {
    bool isSelected = _selectedMethod == method;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (method == 'phone') {
            _showMessage('التسجيل بالهاتف يحتاج خدمة رسائل SMS، وسيتم تفعيله لاحقًا.', Colors.orange);
            return;
          }
          setState(() => _selectedMethod = method);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white.withOpacity(0.22) : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            border: isSelected
                ? Border.all(color: Colors.white.withOpacity(0.35), width: 1.2)
                : null,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ]
                : [],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: isSelected ? const Color(0xFF38BDF8) : Colors.white60,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white70,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLiquidTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isPassword = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: isPassword,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
        prefixIcon: Icon(icon, color: const Color(0xFF38BDF8), size: 20),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
        ),
      ),
    );
  }
}
