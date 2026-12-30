import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/login_screen.dart';
import 'screens/peminjam/peminjam_shell.dart';
import 'state/app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SimrtMobileApp());
}

class SimrtMobileApp extends StatefulWidget {
  const SimrtMobileApp({super.key});

  @override
  State<SimrtMobileApp> createState() => _SimrtMobileAppState();
}

/// Mengamati siklus hidup Android (CPMK-TIO5023-1):
/// resumed, inactive, paused, detached -> sinkronisasi ulang data otomatis saat kembali ke foreground.
class _SimrtMobileAppState extends State<SimrtMobileApp>
    with WidgetsBindingObserver {
  final AppState _appState = AppState();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _wasLoggedIn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appState.addListener(_handleAuthNavigationReset);
    _appState.bootstrap();
  }

  void _handleAuthNavigationReset() {
    final isLoggedIn = _appState.currentUser != null;
    if (_wasLoggedIn && !isLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      });
    }
    _wasLoggedIn = isLoggedIn;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _appState.handleLifecycleChange(state.name);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _appState.removeListener(_handleAuthNavigationReset);
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _appState,
      builder: (context, _) {
        Widget home;
        if (!_appState.initialized) {
          home = const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        } else if (_appState.currentUser == null) {
          home = LoginScreen(appState: _appState);
        } else if (_appState.currentUser!.isAdmin) {
          home = AdminShell(appState: _appState);
        } else {
          home = PeminjamShell(appState: _appState);
        }

        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'SIMRT Mobile',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: home,
        );
      },
    );
  }
}
