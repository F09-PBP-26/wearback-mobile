
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:wearback_mobile/auth/auth_state.dart';
import 'package:wearback_mobile/core/navigation/module_shell.dart';

class TesterLoginScreen extends StatefulWidget {
  const TesterLoginScreen({super.key});

  @override
  State<TesterLoginScreen> createState() =>
      _TesterLoginScreenState();
}

class _TesterLoginScreenState extends State<TesterLoginScreen> {
  final TextEditingController _tokenController =
      TextEditingController();

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  void _loginAsTester() {
    final token = _tokenController.text.trim();

    if (token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan token terlebih dahulu.'),
        ),
      );
      return;
    }

    context.read<AuthState>().loginAsTester(token);

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const ModuleShell(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WearBack - Tester Login'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.checkroom,
              size: 64,
            ),
            const SizedBox(height: 24),
            const Text(
              'Fake Login',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Masukkan token backend untuk '
              'menguji aplikasi WearBack.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _tokenController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Backend Token',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loginAsTester,
                child: const Text('Login sebagai Tester'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
