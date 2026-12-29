
import 'package:flutter/material.dart';

import 'database/database_helper.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/dashboard_screen.dart';
import 'services/session_service.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.database;
  runApp(const StockTrackApp());
}

class StockTrackApp extends StatelessWidget {
  const StockTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    const lavender = Color(0xFFB9A5D5);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'StockTrack',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: lavender,
          brightness: Brightness.light,
        ).copyWith(
          primary: const Color(0xFF80649F),
          secondary: const Color(0xFFA7CDB8),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFFAF7F2),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final SessionService _session = SessionService();
  final AuthService _auth = AuthService();

  int? _userId;
  bool _checking = true;
  bool _showRegister = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    final id = await _session.getLoggedInUserId();

    if (!mounted) return;

    setState(() {
      _userId = id;
      _checking = false;
    });
  }

  Future<bool> _onLogin(String email, String password) async {
    final id = await _auth.login(
      email: email,
      password: password,
    );

    if (id == null) return false;

    await _session.saveSession(id);

    if (!mounted) return true;

    setState(() {
      _userId = id;
    });

    return true;
  }

  Future<int> _onRegister(
      String name,
      String email,
      String password,
      ) async {
    final id = await _auth.register(
      name: name,
      email: email,
      password: password,
    );

    await _session.saveSession(id);

    if (mounted) {
      setState(() {
        _userId = id;
        _showRegister = false;
      });
    }

    return id;
  }

  Future<void> _logout() async {
    await _session.clearSession();

    if (!mounted) return;

    setState(() {
      _userId = null;
      _showRegister = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF80649F),
          ),
        ),
      );
    }

    if (_userId != null) {
      return DashboardScreen(
        key: ValueKey(_userId),
        userId: _userId!,
        onLogout: _logout,
      );
    }

    if (_showRegister) {
      return RegisterScreen(onRegister: _onRegister);
    }

    return LoginScreen(
      onLogin: _onLogin,
      onRegister: () {
        setState(() {
          _showRegister = true;
        });
      },
    );
  }
}
