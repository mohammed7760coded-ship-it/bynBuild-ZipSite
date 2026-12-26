import 'package:flutter/material.dart';
import 'config.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/github_service.dart';
import 'services/storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ZipSiteApp());
}

class ZipSiteApp extends StatefulWidget {
  const ZipSiteApp({super.key});

  @override
  State<ZipSiteApp> createState() => _ZipSiteAppState();
}

class _ZipSiteAppState extends State<ZipSiteApp> {
  bool _booting = true;
  bool _isAr = true;
  String? _token;
  GitHubUser? _user;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final lang = await StorageService.getLanguage();
    final token = await StorageService.getToken();
    GitHubUser? user;
    if (token != null && token.isNotEmpty) {
      try {
        user = await GitHubService.getUser(token);
      } catch (_) {
        await StorageService.clearAuth();
      }
    }
    if (!mounted) return;
    setState(() {
      _isAr = lang == 'ar';
      _token = user != null ? token : null;
      _user = user;
      _booting = false;
    });
  }

  void _toggleLang() {
    final nextAr = !_isAr;
    setState(() => _isAr = nextAr);
    StorageService.saveLanguage(nextAr ? 'ar' : 'en');
  }

  Future<void> _logout() async {
    await StorageService.clearAuth();
    setState(() {
      _token = null;
      _user = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppColors.bgDeep,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          secondary: AppColors.accent,
          surface: AppColors.surface,
        ),
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: _booting
          ? const Scaffold(
              backgroundColor: AppColors.bgDeep,
              body: Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              ),
            )
          : (_token != null && _user != null)
              ? HomeShell(
                  token: _token!,
                  user: _user!,
                  isAr: _isAr,
                  onToggleLang: _toggleLang,
                  onLogout: _logout,
                )
              : LoginScreen(
                  isAr: _isAr,
                  onToggleLang: _toggleLang,
                  onLoggedIn: (token, user) {
                    setState(() {
                      _token = token;
                      _user = user;
                    });
                  },
                ),
    );
  }
}
