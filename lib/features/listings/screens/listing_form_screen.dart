import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/listings/models/listing.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';

class ListingFormScreen extends StatefulWidget {
  final ListingApiClient client;
  final Listing? listing;
  final String? initialLocation;
  final String? initialContactEmail;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;

  const ListingFormScreen({
    super.key,
    required this.client,
    this.listing,
    this.initialLocation,
    this.initialContactEmail,
    this.onAuthenticate,
    this.onAuthenticationExpired,
  });

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controllers;
  String? _category;
  String? _condition;
  bool _submitting = false;
  bool _authExpired = false;
  String? _serverError;
  Map<String, String> _fieldErrors = {};

  bool get _isEditing => widget.listing != null;

  @override
  void initState() {
    super.initState();
    final l = widget.listing;
    _controllers = {
      'name': TextEditingController(text: l?.name ?? ''),
      'price': TextEditingController(text: l?.price ?? ''),
      'size': TextEditingController(text: l?.size ?? ''),
      'stock': TextEditingController(text: '${l?.stock ?? 1}'),
      'description': TextEditingController(text: l?.description ?? ''),
      'image_url': TextEditingController(text: l?.imageUrl ?? ''),
      'brand': TextEditingController(text: l?.brand ?? ''),
      'material': TextEditingController(text: l?.material ?? ''),
      'style': TextEditingController(text: l?.style ?? ''),
      'location': TextEditingController(text: l?.location ?? widget.initialLocation ?? ''),
      'contact_email': TextEditingController(text: l?.contactEmail ?? widget.initialContactEmail ?? ''),
    };
    _category = l != null && ListingFilter.categories.any((c) => c.value == l.category) ? l.category : null;
    _condition = l != null && ListingFilter.conditions.any((c) => c.value == l.condition) ? l.condition : null;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _text(String key) => _controllers[key]!.text.trim();

  void _clearFieldError(String key) {
    if (_fieldErrors.containsKey(key)) {
      setState(() => _fieldErrors = Map.of(_fieldErrors)..remove(key));
    }
  }

  Future<void> _handleReauthenticate() async {
    final authenticate = widget.onAuthenticate;
    if (authenticate == null) return;
    final signedIn = await authenticate();
    if (!mounted || !signedIn) return;
    setState(() {
      _authExpired = false;
      _serverError = null;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _authExpired = false;
      _serverError = null;
      _fieldErrors = {};
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    final input = ListingInput(
      name: _text('name'),
      price: _text('price'),
      category: _category!,
      size: _text('size'),
      condition: _condition!,
      stock: int.parse(_text('stock')),
      description: _text('description'),
      imageUrl: _text('image_url'),
      brand: _text('brand'),
      material: _text('material'),
      style: _text('style'),
      location: _text('location'),
      contactEmail: _text('contact_email'),
    );

    try {
      final saved = _isEditing
          ? await widget.client.updateListing(widget.listing!.id, input)
          : await widget.client.createListing(input);
      if (!mounted) return;
      Navigator.pop(context, saved);
    } on ListingApiException catch (error) {
      if (!mounted) return;
      if (error.isAuthError) {
        await widget.onAuthenticationExpired?.call();
        if (!mounted) return;
        setState(() {
          _authExpired = true;
          _serverError = error.message;
          _submitting = false;
        });
        return;
      }
      final mapped = <String, String>{};
      for (final entry in error.fieldErrors.entries) {
        if (entry.value.isNotEmpty) mapped[entry.key] = entry.value.first;
      }
      final nonField = mapped.remove('non_field_errors');
      setState(() {
        _fieldErrors = mapped;
        _serverError = nonField ?? (mapped.isEmpty ? error.message : null);
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _serverError = 'Listing belum dapat disimpan. Coba lagi.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit listing' : 'Tambah listing')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_serverError != null) ...[
                  MaterialBanner(
                    content: Text(_serverError!),
                    backgroundColor: theme.colorScheme.errorContainer,
                    actions: [
                      if (_authExpired && widget.onAuthenticate != null)
                        TextButton(onPressed: _handleReauthenticate, child: const Text('Masuk')),
                      TextButton(
                        onPressed: () => setState(() {
                          _serverError = null;
                          _authExpired = false;
                        }),
                        child: const Text('Tutup'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Text('Informasi wajib', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                _textField('name', 'Nama pakaian *', validator: _requiredValidator(maxLength: 200)),
                _textField(
                  'price',
                  'Harga (Rp) *',
                  hint: 'Contoh: 150000',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: _priceValidator,
                ),
                _dropdownField(
                  fieldKey: 'category',
                  label: 'Kategori *',
                  value: _category,
                  choices: ListingFilter.categories,
                  onChanged: (value) {
                    setState(() => _category = value);
                    _clearFieldError('category');
                  },
                ),
                _textField('size', 'Ukuran *', hint: 'Contoh: M, L, 42', validator: _requiredValidator(maxLength: 32)),
                _dropdownField(
                  fieldKey: 'condition',
                  label: 'Kondisi *',
                  value: _condition,
                  choices: ListingFilter.conditions,
                  onChanged: (value) {
                    setState(() => _condition = value);
                    _clearFieldError('condition');
                  },
                ),
                const SizedBox(height: 8),
                Text('Detail tambahan (opsional)', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                _textField('stock', 'Stok', keyboardType: TextInputType.number, validator: _stockValidator),
                _textField(
                  'image_url',
                  'URL foto (HTTPS)',
                  hint: 'https://...',
                  keyboardType: TextInputType.url,
                  validator: _imageUrlValidator,
                ),
                _textField('description', 'Deskripsi', maxLines: 3),
                _textField('brand', 'Merek'),
                _textField('material', 'Bahan'),
                _textField('style', 'Gaya'),
                _textField('location', 'Lokasi'),
                _textField('contact_email', 'Email kontak', keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_isEditing ? 'Simpan perubahan' : 'Buat listing'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _textField(
    String fieldKey,
    String label, {
    String? hint,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _controllers[fieldKey],
        enabled: !_submitting,
        keyboardType: keyboardType,
        maxLines: maxLines,
        onChanged: (_) => _clearFieldError(fieldKey),
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: _fieldErrors[fieldKey],
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _dropdownField({
    required String fieldKey,
    required String label,
    required String? value,
    required List<({String value, String label})> choices,
    required ValueChanged<String?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        items: [for (final choice in choices) DropdownMenuItem(value: choice.value, child: Text(choice.label))],
        onChanged: _submitting ? null : onChanged,
        validator: (v) => v == null || v.isEmpty ? 'Wajib dipilih.' : null,
        decoration: InputDecoration(
          labelText: label,
          errorText: _fieldErrors[fieldKey],
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  String? Function(String?) _requiredValidator({int? maxLength}) {
    return (value) {
      final trimmed = (value ?? '').trim();
      if (trimmed.isEmpty) return 'Wajib diisi.';
      if (maxLength != null && trimmed.length > maxLength) {
        return 'Maksimal $maxLength karakter.';
      }
      return null;
    };
  }

  String? _priceValidator(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Wajib diisi.';
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(trimmed)) {
      return 'Masukkan angka tanpa pemisah ribuan.';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) return 'Harga harus lebih dari 0.';
    return null;
  }

  String? _stockValidator(String? value) {
    final trimmed = (value ?? '').trim();
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0 || parsed > 9999) {
      return 'Stok harus antara 0 sampai 9999.';
    }
    return null;
  }

  String? _imageUrlValidator(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'Gunakan URL HTTPS yang valid.';
    }
    return null;
  }
}
