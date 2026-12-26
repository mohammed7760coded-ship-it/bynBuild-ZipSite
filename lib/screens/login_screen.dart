import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../l10n.dart';
import '../services/github_service.dart';
import '../services/storage_service.dart';

class LoginScreen extends StatefulWidget {
  final bool isAr;
  final VoidCallback onToggleLang;
  final void Function(String token, GitHubUser user) onLoggedIn;

  const LoginScreen({
    super.key,
    required this.isAr,
    required this.onToggleLang,
    required this.onLoggedIn,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _loading = false;
  Timer? _pollTimer;

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  L10n get l => L10n(widget.isAr);

  Future<void> _startDeviceFlow() async {
    if (AppConfig.githubClientId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          content: Text(
            l.t(
              'أضف GITHUB_CLIENT_ID في lib/config.dart أو استخدم الدخول بالرمز الشخصي أدناه.',
              'Add GITHUB_CLIENT_ID in lib/config.dart or use Personal Access Token below.',
            ),
            style: const TextStyle(color: AppColors.textPrimary),
          ),
        ),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final session = await GitHubService.startDeviceFlow();
      setState(() => _loading = false);
      if (!mounted) return;
      _showDeviceCodeDialog(session);
    } catch (e) {
      setState(() => _loading = false);
      _showError(e.toString());
    }
  }

  void _showDeviceCodeDialog(DeviceFlowSession session) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      Duration(seconds: session.interval),
      (timer) async {
        try {
          final token = await GitHubService.pollDeviceToken(session.deviceCode);
          if (token != null) {
            timer.cancel();
            final user = await GitHubService.getUser(token);
            await StorageService.saveToken(token);
            await StorageService.saveUsername(user.login);
            if (!mounted) return;
            Navigator.of(context).pop();
            widget.onLoggedIn(token, user);
          }
        } catch (e) {
          timer.cancel();
          if (!mounted) return;
          Navigator.of(context).pop();
          _showError(e.toString());
        }
      },
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          l.t('أدخل الكود في GitHub', 'Enter code on GitHub'),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.bgDeep,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.accent),
              ),
              child: Text(
                session.userCode,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 28,
                  letterSpacing: 4,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l.t(
                'انسخ الكود وافتح صفحة التحقق لإكمال الربط.',
                'Copy the code and open the verification page to finish.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              color: AppColors.accent,
              backgroundColor: AppColors.bgDeep,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              _pollTimer?.cancel();
              Navigator.of(ctx).pop();
            },
            child: Text(l.t('إلغاء', 'Cancel'),
                style: const TextStyle(color: AppColors.textMuted)),
          ),
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: session.userCode));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l.t('تم نسخ الكود', 'Code copied'))),
              );
            },
            child: Text(l.t('نسخ', 'Copy'),
                style: const TextStyle(color: AppColors.accent)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => launchUrl(
              Uri.parse(session.verificationUri),
              mode: LaunchMode.externalApplication,
            ),
            child: Text(l.t('فتح GitHub', 'Open GitHub'),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showTokenDialog() {
    final controller = TextEditingController();
    bool checking = false;
    String? err;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.t('الدخول برمز GitHub الشخصي', 'Sign in with Personal Token'),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.t(
                  'أنشئ Token بصلاحية repo من إعدادات GitHub والصقه هنا.',
                  'Create a token with "repo" scope in GitHub settings and paste it here.',
                ),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                obscureText: true,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'ghp_xxxxxxxxxxxx',
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.bgDeep,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              if (err != null) ...[
                const SizedBox(height: 10),
                Text(err!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: checking
                    ? null
                    : () async {
                        final token = controller.text.trim();
                        if (token.isEmpty) {
                          setModalState(() => err = l.t('أدخل الرمز أولاً', 'Enter token first'));
                          return;
                        }
                        setModalState(() {
                          checking = true;
                          err = null;
                        });
                        try {
                          final user = await GitHubService.getUser(token);
                          await StorageService.saveToken(token);
                          await StorageService.saveUsername(user.login);
                          if (!mounted) return;
                          Navigator.of(ctx).pop();
                          widget.onLoggedIn(token, user);
                        } catch (e) {
                          setModalState(() {
                            checking = false;
                            err = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: checking
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        l.t('تحقق ودخول', 'Verify & Sign In'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.danger,
        content: Text(msg.replaceFirst('Exception: ', '')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: widget.onToggleLang,
                    icon: const Icon(Icons.language, color: AppColors.accent, size: 18),
                    label: Text(
                      widget.isAr ? 'English' : 'العربية',
                      style: const TextStyle(color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, AppColors.accent],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Icon(
                          Icons.folder_zip_rounded,
                          size: 46,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'ZipSite',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l.t(
                          'انشر مواقعك من ملف ZIP عبر GitHub خلال ثوانٍ مباشرة من هاتفك.',
                          'Deploy websites from ZIP files via GitHub in seconds.',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _loading ? null : _startDeviceFlow,
                          icon: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, color: Colors.white),
                          label: Text(
                            l.t('تسجيل الدخول بـ GitHub (كود)', 'Sign in with GitHub (Code)'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _showTokenDialog,
                          icon: const Icon(Icons.key_rounded, color: AppColors.accent),
                          label: Text(
                            l.t('الدخول بالرمز الشخصي (Token)', 'Sign in with Token'),
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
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
