import 'dart:io';
import 'package:flutter/material.dart';
import 'payslip_screen.dart';

Future<void> startBackend() async {
  try {
    if (!Platform.isWindows) return;

    if (await _isBackendRunning()) {
      debugPrint('Backend already running');
      return;
    }

    final backendExe = _findBackendExecutable();
    if (backendExe == null) {
      debugPrint('Backend Error: server.exe not found');
      return;
    }

    await Process.start(
      backendExe.path,
      [],
      mode: ProcessStartMode.detached,
      workingDirectory: backendExe.parent.path,
    );

    debugPrint('Backend Started: ${backendExe.path}');
  } catch (e) {
    debugPrint('Backend Error: $e');
  }
}

Future<bool> _isBackendRunning() async {
  final client = HttpClient();
  try {
    final request = await client
        .getUrl(Uri.parse('http://127.0.0.1:3000/health'))
        .timeout(const Duration(milliseconds: 700));
    final response = await request.close().timeout(
      const Duration(milliseconds: 700),
    );
    return response.statusCode >= 200 && response.statusCode < 500;
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}

File? _findBackendExecutable() {
  final appDirectory = File(Platform.resolvedExecutable).parent;
  final currentDirectory = Directory.current;

  final candidates = [
    File('${appDirectory.path}\\backend\\server.exe'),
    File('${appDirectory.path}\\server.exe'),
    File('${currentDirectory.path}\\backend\\server.exe'),
    File('${currentDirectory.path}\\server.exe'),
  ];

  for (final candidate in candidates) {
    if (candidate.existsSync()) return candidate;
  }

  return null;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Auto start backend
  await startBackend();

  runApp(const SalarySlipApp());
}

class SalarySlipApp extends StatelessWidget {
  const SalarySlipApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kavya Infoweb Salary Slip',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2458A6)),
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String adminEmail = 'admin@kavyainfoweb.com';
  static const String adminPassword = 'Admin@123';

  final email = TextEditingController(text: adminEmail);
  final password = TextEditingController();

  String? error;
  bool showPassword = false;
  bool isLoading = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    setState(() {
      isLoading = true;
      error = null;
    });

    await Future.delayed(const Duration(milliseconds: 500));

    if (email.text.trim() == adminEmail && password.text == adminPassword) {
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PayslipScreen()),
      );
    } else {
      setState(() {
        error = 'Invalid admin email or password';
      });
    }

    setState(() {
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.account_circle,
                      size: 72,
                      color: Color(0xFF2458A6),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Admin Login',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'Kavya Infoweb Salary Slip Generator',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),

                    const SizedBox(height: 28),

                    TextField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextField(
                      controller: password,
                      obscureText: !showPassword,
                      onSubmitted: (_) => login(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        suffixIcon: IconButton(
                          tooltip: showPassword
                              ? 'Hide password'
                              : 'Show password',
                          onPressed: () {
                            setState(() {
                              showPassword = !showPassword;
                            });
                          },
                          icon: Icon(
                            showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                    ),

                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: isLoading ? null : login,
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: isLoading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Login',
                                style: TextStyle(fontSize: 16),
                              ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    const Text(
                      'Default password: Admin@123',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
