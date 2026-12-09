import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wearback_mobile/features/account/models/auth_user.dart';
import 'package:wearback_mobile/features/account/screens/login_register_screen.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';

class AccountScreen extends StatelessWidget {
  final AuthSessionController session;
  final VoidCallback onEditProfile;
  final VoidCallback onOpenCatalog;
  final VoidCallback onOpenAuctions;
  final VoidCallback onOpenReviews;
  final VoidCallback onOpenDropoff;

  const AccountScreen({
    super.key,
    required this.session,
    required this.onEditProfile,
    required this.onOpenCatalog,
    required this.onOpenAuctions,
    required this.onOpenReviews,
    required this.onOpenDropoff,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Column(
        children: [
          _header(context),
          Expanded(child: _content(context)),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _AccountColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SvgPicture.asset('assets/img/brand.svg', width: 112, height: 36, fit: BoxFit.contain),
          if (session.user != null)
            OutlinedButton(
              onPressed: onEditProfile,
              style: OutlinedButton.styleFrom(
                foregroundColor: _AccountColors.ink,
                side: const BorderSide(color: _AccountColors.border),
                padding: const EdgeInsets.symmetric(horizontal: 13),
                minimumSize: const Size(0, 34),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Edit profil', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            )
          else
            TextButton(
              onPressed: session.isLoading ? null : () => _openAuth(context, register: false),
              child: const Text('Masuk'),
            ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (session.isLoading && !session.initialized) {
      return const Center(child: CircularProgressIndicator());
    }

    final user = session.user;
    if (user == null) return _guestContent(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
      children: [
        _profileCard(user),
        const SizedBox(height: 16),
        const _SectionLabel('JUAL & AKTIVITAS'),
        const SizedBox(height: 6),
        _menuCard([
          _MenuEntry(Icons.storefront_outlined, 'Dashboard penjual', 'Kelola listing dan pengiriman', onOpenCatalog),
          _MenuEntry(Icons.gavel_outlined, 'Lelang saya', 'Lihat aktivitas lelang', onOpenAuctions),
          _MenuEntry(Icons.star_outline, 'Ulasan & Rating', 'Tulis dan kelola ulasan pembelianmu', onOpenReviews),
          _MenuEntry(Icons.location_on_outlined, 'Lokasi drop-off', 'Temukan titik drop-off terdekat', onOpenDropoff),
        ]),
        const SizedBox(height: 16),
        const _SectionLabel('AKUN'),
        const SizedBox(height: 6),
        _menuCard([
          _MenuEntry(
            Icons.home_outlined,
            'Profil & lokasi',
            user.location.isEmpty ? 'Tambahkan lokasi kamu' : user.location,
            onEditProfile,
          ),
          _MenuEntry(
            Icons.logout,
            'Keluar',
            'Keluar dari akun WearBack',
            () => _confirmLogout(context),
            destructive: true,
          ),
        ]),
        if (session.restoreError != null) ...[
          const SizedBox(height: 12),
          Text(session.restoreError!, style: const TextStyle(color: Color(0xFF9C3F21))),
        ],
      ],
    );
  }

  Widget _guestContent(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (session.restoreError != null) ...[_errorCard(context), const SizedBox(height: 12)],
        Container(
          padding: const EdgeInsets.all(20),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                radius: 25,
                backgroundColor: _AccountColors.softGreen,
                child: Icon(Icons.person_outline, color: _AccountColors.ink),
              ),
              const SizedBox(height: 14),
              Text('Selamat datang di WearBack', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text(
                'Masuk atau daftar untuk mengelola profil dan aktivitasmu.',
                style: TextStyle(color: _AccountColors.muted, height: 1.4),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => _openAuth(context, register: false), child: const Text('Masuk')),
              ),
              Center(
                child: TextButton(
                  onPressed: () => _openAuth(context, register: true),
                  child: const Text('Belum punya akun? Daftar'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorCard(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(session.restoreError!),
            TextButton(onPressed: session.restore, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(AuthUser user) {
    final fullName = user.fullName.trim().isEmpty ? user.username : user.fullName.trim();
    final initials = fullName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final location = user.location.isEmpty ? 'Lokasi belum diatur' : user.location;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _AccountColors.ink,
                child: Text(
                  initials.isEmpty ? 'WB' : initials,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, color: _AccountColors.ink, fontFamily: 'serif'),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '@${user.username} · $location',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: _AccountColors.muted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(color: _AccountColors.softGreen, borderRadius: BorderRadius.circular(7)),
                child: const Text(
                  '★ —',
                  style: TextStyle(fontSize: 11, color: _AccountColors.ink, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: _AccountColors.border),
          ),
          const Row(
            children: [
              _ProfileStat(value: '—', label: 'Listing'),
              _ProfileStat(value: '—', label: 'Pesanan'),
              _ProfileStat(value: '—', label: 'Ulasan'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _menuCard(List<_MenuEntry> entries) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: _AccountColors.border),
            _menuRow(entries[index]),
          ],
        ],
      ),
    );
  }

  Widget _menuRow(_MenuEntry entry) {
    final foreground = entry.destructive ? const Color(0xFF9D4D2B) : _AccountColors.ink;
    final background = entry.destructive ? const Color(0xFFFAEEE8) : _AccountColors.softGreen;
    return InkWell(
      onTap: session.isBusy ? null : entry.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(9)),
              child: Icon(entry.icon, size: 18, color: foreground),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: foreground),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: _AccountColors.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: _AccountColors.muted, size: 21),
          ],
        ),
      ),
    );
  }

  Future<void> _openAuth(BuildContext context, {required bool register}) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LoginRegisterScreen(session: session, register: register),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu perlu masuk kembali untuk membuka fitur akun.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Keluar')),
        ],
      ),
    );
    if (shouldLogout != true || !context.mounted) return;

    try {
      await session.logout();
    } on AuthApiException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: _AccountColors.border),
    boxShadow: const [BoxShadow(color: Color(0x0B263B2E), blurRadius: 12, offset: Offset(0, 3))],
  );
}

class _AccountColors {
  static const border = Color(0xFFE1E6DF);
  static const ink = Color(0xFF263D30);
  static const muted = Color(0xFF69756B);
  static const softGreen = Color(0xFFEAF0E8);
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: _AccountColors.muted),
  );
}

class _ProfileStat extends StatelessWidget {
  final String value;
  final String label;
  const _ProfileStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 18, color: _AccountColors.ink, fontFamily: 'serif'),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 10, color: _AccountColors.muted)),
      ],
    ),
  );
}

class _MenuEntry {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  const _MenuEntry(this.icon, this.title, this.subtitle, this.onTap, {this.destructive = false});
}
