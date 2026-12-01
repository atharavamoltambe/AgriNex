import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/auth_controller.dart';
import '../../core/theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _otpSent = false;
  bool _consentChecked = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  String? _validatePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 10) {
      return 'Please enter a valid 10-digit mobile number.';
    }
    return null;
  }

  Future<void> _sendOtp() async {
    final phoneErr = _validatePhone(_phoneCtrl.text);
    if (phoneErr != null) {
      setState(() => _error = phoneErr);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
      await context.read<AuthController>().requestOtp(digits);
      if (mounted) setState(() => _otpSent = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (!_consentChecked) {
      setState(() => _error = 'Please accept the privacy consent to continue.');
      return;
    }
    final otp = _otpCtrl.text.trim();
    if (otp.length < 4) {
      setState(() => _error = 'Enter the OTP sent to your phone.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
      await context.read<AuthController>().verifyOtp(
            phone: digits,
            otp: otp,
            name: _nameCtrl.text.trim(),
          );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthController>();

    return Scaffold(
      backgroundColor: AppTheme.bone,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 52, 20, 32),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.bottleGreen, AppTheme.emerald],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/images/app_logo.png',
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            l10n.appTitle,
                            style: const TextStyle(
                              color: AppTheme.pureWhite,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.pureWhite.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButton<String>(
                          value: auth.localeCode,
                          dropdownColor: AppTheme.bottleGreen,
                          iconEnabledColor: AppTheme.pureWhite,
                          style: const TextStyle(color: AppTheme.pureWhite, fontWeight: FontWeight.w700),
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(value: 'en', child: Text('English')),
                            DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
                            DropdownMenuItem(value: 'mr', child: Text('मराठी')),
                          ],
                          onChanged: (val) {
                            if (val != null) auth.setLocale(val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10n.loginTitle,
                    style: const TextStyle(
                      color: AppTheme.pureWhite,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.loginSubtitle,
                    style: const TextStyle(color: AppTheme.bone, fontSize: 14),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                          labelText: l10n.phoneLabel,
                          hintText: '9876543210',
                          counterText: '',
                          prefixText: '+91 ',
                          prefixIcon: const Icon(Icons.phone_android, color: AppTheme.emerald),
                        ),
                      ),
                      if (_otpSent) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Farmer Name (optional)',
                            prefixIcon: Icon(Icons.person_outline, color: AppTheme.walnutBrown),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: InputDecoration(
                            labelText: l10n.enterOtp,
                            counterText: '',
                            prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.emerald),
                          ),
                        ),
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          value: _consentChecked,
                          activeColor: AppTheme.emerald,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(l10n.privacyConsent, style: const TextStyle(fontSize: 13)),
                          onChanged: (v) => setState(() => _consentChecked = v ?? false),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.vermilion.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.vermilion.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(color: AppTheme.vermilion, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.tangerine,
                          disabledBackgroundColor: AppTheme.tangerine.withValues(alpha: 0.7),
                          foregroundColor: AppTheme.pureWhite,
                          disabledForegroundColor: AppTheme.pureWhite,
                        ),
                        onPressed: _submitting ? null : (_otpSent ? _verifyOtp : _sendOtp),
                        child: _submitting
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppTheme.pureWhite),
                              )
                            : Text(_otpSent ? l10n.verifyOtp : l10n.sendOtp),
                      ),
                      if (_otpSent)
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: AppTheme.emerald),
                          onPressed: _submitting ? null : _sendOtp,
                          child: Text(l10n.sendOtp),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
