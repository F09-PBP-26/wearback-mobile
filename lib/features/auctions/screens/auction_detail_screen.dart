import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wearback_mobile/core/config/image_url.dart';
import 'package:wearback_mobile/features/auctions/models/auction.dart';
import 'package:wearback_mobile/features/auctions/services/auction_service.dart';

String? parseAuctionBidAmount(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(trimmed)) {
    return trimmed.replaceAll('.', '');
  }
  if (RegExp(r'^\d{1,3}(\.\d{3})+,\d{1,2}$').hasMatch(trimmed)) {
    return trimmed.replaceAll('.', '').replaceAll(',', '.');
  }
  if (RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(trimmed)) {
    return trimmed.replaceAll(',', '.');
  }
  return null;
}

class AuctionDetailScreen extends StatefulWidget {
  final int auctionId;
  final AuctionApiClient? client;
  final bool authenticated;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;
  final VoidCallback? onChanged;

  const AuctionDetailScreen({
    super.key,
    required this.auctionId,
    this.client,
    this.authenticated = false,
    this.onAuthenticate,
    this.onAuthenticationExpired,
    this.onChanged,
  });

  @override
  State<AuctionDetailScreen> createState() => _AuctionDetailScreenState();
}

class _AuctionDetailScreenState extends State<AuctionDetailScreen> {
  late final AuctionApiClient _client;
  late final bool _ownsClient;
  final TextEditingController _amountController = TextEditingController();
  AuctionListing? _auction;
  String? _error;
  bool _loading = true;
  bool _submitting = false;
  bool _authenticated = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client = widget.client ?? AuctionApiClient();
    _authenticated = widget.authenticated;
    _load();
  }

  @override
  void dispose() {
    _request++;
    _amountController.dispose();
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _client.fetchAuction(widget.auctionId);
      if (!mounted || request != _request) return;
      setState(() {
        _auction = result;
        _loading = false;
      });
    } on AuctionApiException catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = 'Detail lelang belum dapat dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  Future<bool> _ensureAuthenticated() async {
    if (_authenticated) return true;
    final authenticate = widget.onAuthenticate;
    if (authenticate == null) {
      _showMessage('Masuk ke akun terlebih dahulu untuk menawar.');
      return false;
    }
    final signedIn = await authenticate();
    if (!mounted || !signedIn) return false;
    setState(() => _authenticated = true);
    await _load();
    return mounted;
  }

  Future<void> _submitBid() async {
    if (_submitting) return;
    final initial = _auction;
    if (initial == null || initial.isSeller || initial.auctionEnded || initial.hasPendingBid) return;
    if (!await _ensureAuthenticated()) return;

    final auction = _auction;
    if (auction == null) return;
    if (auction.isSeller) {
      _showMessage('Kamu adalah penjual barang ini.');
      return;
    }
    if (auction.auctionEnded) {
      _showMessage('Lelang telah berakhir.');
      return;
    }
    if (auction.hasPendingBid) {
      _showMessage('Menunggu persetujuan tawaran pertama.');
      return;
    }

    final amount = parseAuctionBidAmount(_amountController.text);
    final parsed = amount == null ? null : double.tryParse(amount);
    if (amount == null || parsed == null || !parsed.isFinite || parsed <= 0) {
      _showMessage('Masukkan tawaran dengan nominal yang valid dan lebih dari Rp0.');
      return;
    }
    if (auction.auctionStarted && parsed <= (double.tryParse(auction.currentPrice) ?? 0)) {
      _showMessage('Tawaran harus lebih tinggi dari ${auction.currentPriceDisplay}.');
      return;
    }

    setState(() => _submitting = true);
    try {
      final result = await _client.submitBid(auction.id, amount);
      if (!mounted) return;
      setState(() {
        _auction = result.auction;
        _submitting = false;
      });
      _amountController.clear();
      _showMessage(result.message);
      widget.onChanged?.call();
    } on AuctionApiException catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      if (error.isAuthError) {
        await widget.onAuthenticationExpired?.call();
        if (!mounted) return;
        setState(() => _authenticated = false);
      }
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showMessage('Tawaran belum dapat dikirim. Coba lagi.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEEF2ED),
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF263D30),
      title: const Text('Detail lelang'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFF263D30),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Center(child: CircularProgressIndicator(color: Color(0xFF263D30))),
            )
          else if (_error != null)
            _errorCard()
          else if (_auction != null) ...[
            _auctionContent(_auction!),
            const SizedBox(height: 12),
            _bidHistory(_auction!),
          ],
        ],
      ),
    ),
    bottomNavigationBar: !_loading && _error == null && _auction != null ? _bidBar(_auction!) : null,
  );

  Widget _errorCard() => Container(
    padding: const EdgeInsets.all(20),
    decoration: _cardDecoration(),
    child: Column(
      children: [
        Text(
          _error!,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF69756B)),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
      ],
    ),
  );

  Widget _auctionContent(AuctionListing auction) => Container(
    decoration: _cardDecoration(),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1.15,
          child: Builder(
            builder: (context) {
              final normalizedUrl = normalizeImageUrl(auction.imageUrl);
              return normalizedUrl.isEmpty
                  ? _imagePlaceholder()
                  : Image.network(normalizedUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => _imagePlaceholder());
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      auction.category.isEmpty ? 'PAKAIAN' : auction.category.replaceAll('_', ' ').toUpperCase(),
                      style: const TextStyle(color: Color(0xFF69756B), fontSize: 10, letterSpacing: 0.8),
                    ),
                  ),
                  _statusBadge(auction),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                auction.name,
                style: const TextStyle(color: Color(0xFF263D30), fontSize: 20, fontWeight: FontWeight.w700),
              ),
              if (auction.sellerName.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Dijual oleh ${auction.sellerName}', style: const TextStyle(color: Color(0xFF69756B))),
              ],
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: _priceColumn(
                      auction.totalBids == 0 ? 'Harga listing' : 'Tawaran tertinggi',
                      auction.totalBids == 0 ? auction.startingPriceDisplay : auction.currentPriceDisplay,
                      prominent: true,
                    ),
                  ),
                  _priceColumn('Jumlah tawaran', '${auction.totalBids}', alignEnd: true),
                ],
              ),
              if (auction.auctionEndAt != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFEAF0E8), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined, size: 18, color: Color(0xFF263D30)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          auction.auctionEnded ? 'Lelang telah berakhir' : 'Sisa waktu',
                          style: const TextStyle(color: Color(0xFF263D30), fontSize: 12),
                        ),
                      ),
                      _DetailCountdown(endAt: auction.auctionEndAt!),
                    ],
                  ),
                ),
              ],
              if (auction.hasPendingBid) ...[
                const SizedBox(height: 12),
                _notice('Tawaran pertama sedang menunggu persetujuan penjual. Lelang dimulai setelah disetujui.'),
              ] else if (!auction.auctionStarted && !auction.auctionEnded) ...[
                const SizedBox(height: 12),
                _notice('Tawaran pertama dapat bernilai berapa pun di atas Rp0 dan harus disetujui penjual.'),
              ],
              if (auction.description.trim().isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'Deskripsi',
                  style: TextStyle(color: Color(0xFF263D30), fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(auction.description, style: const TextStyle(color: Color(0xFF536057), height: 1.45)),
              ],
              if (auction.size.isNotEmpty || auction.condition.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: [
                    if (auction.size.isNotEmpty) _infoChip('Ukuran ${auction.size}'),
                    if (auction.condition.isNotEmpty) _infoChip(auction.condition.replaceAll('_', ' ')),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  Widget _bidHistory(AuctionListing auction) => Container(
    padding: const EdgeInsets.all(16),
    decoration: _cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Riwayat tawaran (${auction.bids.length})',
          style: const TextStyle(color: Color(0xFF263D30), fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (auction.bids.isEmpty)
          const Text('Belum ada tawaran yang disetujui.', style: TextStyle(color: Color(0xFF69756B), fontSize: 13))
        else
          for (final bid in auction.bids)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 16,
                    backgroundColor: Color(0xFFEAF0E8),
                    child: Icon(Icons.person_outline, size: 18, color: Color(0xFF263D30)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(bid.bidderName, style: const TextStyle(color: Color(0xFF263D30), fontSize: 12)),
                        const SizedBox(height: 2),
                        Text(
                          _formatTime(bid.createdAt),
                          style: const TextStyle(color: Color(0xFF69756B), fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    bid.amountDisplay,
                    style: const TextStyle(color: Color(0xFF263D30), fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
      ],
    ),
  );

  Widget _bidBar(AuctionListing auction) {
    final expired = auction.auctionEndAt != null && !auction.auctionEndAt!.isAfter(DateTime.now());
    final canBid = !auction.isSeller && !auction.auctionEnded && !expired && !auction.hasPendingBid;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE1E6DF))),
        ),
        child: canBid
            ? Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(
                        labelText: 'Tawaran (Rp)',
                        hintText: 'Masukkan nominal',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _submitting ? null : _submitBid,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF263D30),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(102, 48),
                    ),
                    child: _submitting
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Kirim tawaran'),
                  ),
                ],
              )
            : Text(
                auction.isSeller
                    ? 'Kamu adalah penjual barang ini.'
                    : auction.auctionEnded || expired
                    ? 'Lelang telah berakhir.'
                    : 'Menunggu persetujuan tawaran pertama.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF69756B), fontSize: 13),
              ),
      ),
    );
  }

  Widget _statusBadge(AuctionListing auction) {
    final (label, color) = switch (auction.auctionStatus) {
      'live' => ('LELANG AKTIF', const Color(0xFF2E6B45)),
      'ended' => ('BERAKHIR', const Color(0xFF69756B)),
      'awaiting_approval' => ('MENUNGGU PERSETUJUAN', const Color(0xFFC45E2A)),
      _ => ('BUKA', const Color(0xFF263D30)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _priceColumn(String label, String value, {bool prominent = false, bool alignEnd = false}) => Column(
    crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Color(0xFF69756B), fontSize: 11)),
      const SizedBox(height: 4),
      Text(
        value,
        style: TextStyle(color: const Color(0xFF263D30), fontSize: prominent ? 20 : 15, fontWeight: FontWeight.w700),
      ),
    ],
  );

  Widget _notice(String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: const Color(0xFFFFF3E9), borderRadius: BorderRadius.circular(8)),
    child: Text(text, style: const TextStyle(color: Color(0xFF854322), fontSize: 12, height: 1.4)),
  );

  Widget _infoChip(String label) => Chip(
    label: Text(label),
    visualDensity: VisualDensity.compact,
    backgroundColor: const Color(0xFFEAF0E8),
    side: BorderSide.none,
    labelStyle: const TextStyle(color: Color(0xFF263D30), fontSize: 11),
  );

  Widget _imagePlaceholder() => const ColoredBox(
    color: Color(0xFFF5F5F1),
    child: Center(child: Icon(Icons.checkroom_outlined, size: 52, color: Color(0xFF69756B))),
  );

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: const Color(0xFFE1E6DF)),
  );

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }
}

class _DetailCountdown extends StatefulWidget {
  final DateTime endAt;

  const _DetailCountdown({required this.endAt});

  @override
  State<_DetailCountdown> createState() => _DetailCountdownState();
}

class _DetailCountdownState extends State<_DetailCountdown> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _DetailCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endAt != widget.endAt) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    _remaining = widget.endAt.difference(DateTime.now());
    if (_remaining.inSeconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _timer?.cancel();
        return;
      }
      final next = widget.endAt.difference(DateTime.now());
      if (next.inSeconds <= 0) {
        _timer?.cancel();
        _timer = null;
      }
      setState(() => _remaining = next);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = _remaining.inSeconds;
    if (seconds <= 0) return const Text('00:00:00', style: TextStyle(fontWeight: FontWeight.w700));
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    return Text(
      '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}',
      style: const TextStyle(color: Color(0xFF263D30), fontWeight: FontWeight.w700),
    );
  }
}
