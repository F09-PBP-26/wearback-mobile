import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';

class ProfileEditScreen extends StatefulWidget {
  final AuthSessionController session;

  const ProfileEditScreen({super.key, required this.session});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _email;
  late final TextEditingController _location;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = widget.session.user;
    _firstName = TextEditingController(text: user?.firstName ?? '');
    _lastName = TextEditingController(text: user?.lastName ?? '');
    _email = TextEditingController(text: user?.email ?? '');
    _location = TextEditingController(text: user?.location ?? '');
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);
    try {
      await widget.session.updateProfile(
        email: _email.text,
        firstName: _firstName.text,
        lastName: _lastName.text,
        location: _location.text,
      );
      if (mounted) Navigator.pop(context, true);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profil')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.session,
          builder: (context, _) {
            final signedIn = widget.session.user != null;
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (!signedIn) ...[
                    MaterialBanner(
                      content: Text(_error ?? 'Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.'),
                      backgroundColor: Theme.of(context).colorScheme.errorContainer,
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kembali ke akun')),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ] else if (_error != null) ...[
                    MaterialBanner(
                      content: Text(_error!),
                      backgroundColor: Theme.of(context).colorScheme.errorContainer,
                      actions: [TextButton(onPressed: () => setState(() => _error = null), child: const Text('Tutup'))],
                    ),
                    const SizedBox(height: 12),
                  ],
                  _field(_firstName, 'Nama depan', required: true),
                  _field(_lastName, 'Nama belakang', required: true),
                  _field(_email, 'Email', required: true, keyboardType: TextInputType.emailAddress),
                  _field(_location, 'Lokasi', maxLength: 255),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: !signedIn || widget.session.isBusy ? null : _save,
                    child: widget.session.isBusy
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Simpan perubahan'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    int? maxLength,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: keyboardType == TextInputType.emailAddress
            ? TextCapitalization.none
            : TextCapitalization.words,
        maxLength: maxLength,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        validator: (value) {
          final text = (value ?? '').trim();
          if (required && text.isEmpty) return '$label wajib diisi.';
          if (label == 'Email' && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
            return 'Masukkan alamat email yang valid.';
          }
          return null;
        },
      ),
    );
  }
}
