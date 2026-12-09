import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';

class OrderFooterText extends StatelessWidget {
  const OrderFooterText({super.key, required this.order});

  final Order order;

  static const _muted = TextStyle(color: WBColors.muted, fontSize: 14);

  @override
  Widget build(BuildContext context) {
    switch (order.status) {
      case OrderStatus.ongoing:
        return _Countdown(deadline: order.paymentDeadline);
      case OrderStatus.completed:
        return const Text('Pembelian selesai', style: _muted);
      case OrderStatus.delivered:
        return const Text('Barang telah diterima', style: _muted);
      case OrderStatus.paid:
        return const Text('Pembayaran dikonfirmasi · Menunggu penjual menyelesaikan pesanan', style: _muted);
      case OrderStatus.cancelled:
        if (order.paymentExpired) {
          return const Text.rich(
            TextSpan(
              style: _muted,
              children: [
                TextSpan(text: 'Menunggu pembayaran · '),
                TextSpan(
                  text: 'Waktu pembayaran habis',
                  style: TextStyle(color: WBColors.red),
                ),
              ],
            ),
          );
        }
        return const Text('Transaksi ini dibatalkan', style: _muted);
    }
  }
}

class _Countdown extends StatefulWidget {
  const _Countdown({this.deadline});

  final DateTime? deadline;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deadline != widget.deadline) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    final deadline = widget.deadline;
    if (deadline == null || !deadline.isAfter(DateTime.now())) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _timer?.cancel();
        return;
      }
      if (!deadline.isAfter(DateTime.now())) {
        _timer?.cancel();
        _timer = null;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final d = widget.deadline;
    var text = 'Menunggu pembayaran';
    if (d != null) {
      final left = d.difference(DateTime.now());
      if (left.isNegative) {
        text = 'Menunggu pembayaran · Waktu pembayaran habis';
      } else {
        text =
            'Menunggu pembayaran · '
            'Tersisa ${_two(left.inHours)}:${_two(left.inMinutes % 60)}:'
            '${_two(left.inSeconds % 60)}';
      }
    }
    return Text(text, style: const TextStyle(color: WBColors.secondary, fontSize: 14));
  }
}
