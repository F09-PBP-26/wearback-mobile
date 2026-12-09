import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';

class LoginRegisterScreen extends StatefulWidget {
  final AuthSessionController session;
  final bool register;

  const LoginRegisterScreen({super.key, required this.session, this.register = false});

  @override
  State<LoginRegisterScreen> createState() => _LoginRegisterScreenState();
}

class _LoginRegisterScreenState extends State<LoginRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _location = TextEditingController();
  late bool _register;
  bool _obscurePassword = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _register = widget.register;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);

    try {
      if (_register) {
        await widget.session.register(
          email: _email.text,
          password: _password.text,
          firstName: _firstName.text,
          lastName: _lastName.text,
          location: _location.text,
        );
      } else {
        await widget.session.login(email: _email.text, password: _password.text);
      }
      if (mounted) Navigator.pop(context, true);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _register ? 'Buat akun' : 'Masuk';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                _register ? 'Mulai pakai WearBack' : 'Selamat datang kembali',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                _register ? 'Buat akun untuk berbelanja dan menjual pakaian preloved.' : 'Masuk ke akun WearBack kamu.',
                style: const TextStyle(color: Color(0xFF69756B)),
              ),
              const SizedBox(height: 24),
              if (_error != null) ...[
                MaterialBanner(
                  content: Text(_error!),
                  backgroundColor: Theme.of(context).colorScheme.errorContainer,
                  actions: [TextButton(onPressed: () => setState(() => _error = null), child: const Text('Tutup'))],
                ),
                const SizedBox(height: 12),
              ],
              if (_register) ...[
                TextFormField(
                  controller: _firstName,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Nama depan', border: OutlineInputBorder()),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _lastName,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Nama belakang', border: OutlineInputBorder()),
                  validator: _required,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: _register ? const [AutofillHints.email] : null,
                decoration: InputDecoration(
                  labelText: _register ? 'Email' : 'Email atau username',
                  border: const OutlineInputBorder(),
                ),
                validator: _emailValidator,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _obscurePassword,
                textInputAction: _register ? TextInputAction.next : TextInputAction.done,
                autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                decoration: InputDecoration(
                  labelText: 'Kata sandi',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
                validator: (value) {
                  if ((value ?? '').isEmpty) return 'Kata sandi wajib diisi.';
                  if (_register && value!.length < 6) return 'Kata sandi minimal 6 karakter.';
                  return null;
                },
              ),
              if (_register) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _location,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Lokasi (opsional)',
                    hintText: 'Contoh: Depok, Indonesia',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => (value?.length ?? 0) > 255 ? 'Lokasi maksimal 255 karakter.' : null,
                ),
              ],
              const SizedBox(height: 20),
              ListenableBuilder(
                listenable: widget.session,
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: widget.session.isBusy ? null : _submit,
                      child: widget.session.isBusy
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(title),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: widget.session.isBusy
                          ? null
                          : () => setState(() {
                              _register = !_register;
                              _error = null;
                            }),
                      child: Text(_register ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _required(String? value) => (value ?? '').trim().isEmpty ? 'Wajib diisi.' : null;

  String? _emailValidator(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return _register ? 'Email wajib diisi.' : 'Email atau username wajib diisi.';
    if (_register && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Masukkan alamat email yang valid.';
    }
    return null;
  }
}
