import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../core/theme/xingzhi_tokens.dart';

class QuotePage extends StatefulWidget {
  const QuotePage({super.key, required this.state});

  final AppState state;

  @override
  State<QuotePage> createState() => _QuotePageState();
}

class _QuotePageState extends State<QuotePage> {
  static const _quotes = [
    '知止而后有定。',
    '行到水穷处，坐看云起时。',
    '不积跬步，无以至千里。',
    '慎终如始，则无败事。',
  ];

  late final String _quote = _quotes[Random().nextInt(_quotes.length)];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 2), _enterApp);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _enterApp() async {
    if (!mounted) return;
    await widget.state.markQuoteShown();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _enterApp,
                  child: const Text('跳过'),
                ),
              ),
              const Spacer(),
              Image.asset(
                'assets/logo/logo-white.webp',
                width: 112,
                height: 112,
              ),
              const SizedBox(height: 30),
              Text(
                _quote,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(height: 1.45),
              ),
              const SizedBox(height: 14),
              Text(
                '今日一句',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: tokens.secondaryText),
              ),
              const Spacer(),
              Text(
                '行止 · 让行动有方向，让克制有余地',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: tokens.secondaryText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
