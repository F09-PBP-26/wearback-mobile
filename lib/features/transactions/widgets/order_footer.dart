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
        return const Text('Purchase completed', style: _muted);
      case OrderStatus.delivered:
        return const Text('Item delivered', style: _muted);
      case OrderStatus.paid:
        return const Text('Payment confirmed · Waiting for the seller to complete the order', style: _muted);
      case OrderStatus.cancelled:
        if (order.paymentExpired) {
          return const Text.rich(
            TextSpan(
              style: _muted,
              children: [
                TextSpan(text: 'Awaiting payment · '),
                TextSpan(
                  text: 'Payment time expired',
                  style: TextStyle(color: WBColors.red),
                ),
              ],
            ),
          );
        }
        return const Text('This transaction was cancelled', style: _muted);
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
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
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
    var text = 'Awaiting payment';
    if (d != null) {
      final left = d.difference(DateTime.now());
      if (left.isNegative) {
        text = 'Awaiting payment · Payment time expired';
      } else {
        text =
            'Awaiting payment · '
            '${_two(left.inHours)}:${_two(left.inMinutes % 60)}:'
            '${_two(left.inSeconds % 60)} left';
      }
    }
    return Text(text, style: const TextStyle(color: WBColors.secondary, fontSize: 14));
  }
}
