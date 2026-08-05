import 'package:flutter/material.dart';

import '../../services/subscription_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_background.dart';

class SubscriptionPlansPage extends StatefulWidget {
  const SubscriptionPlansPage({super.key});

  @override
  State<SubscriptionPlansPage> createState() => _SubscriptionPlansPageState();
}

class _FeatureRow {
  final String label;
  final bool inFree;

  const _FeatureRow(this.label, {this.inFree = true});
}

class _SubscriptionPlansPageState extends State<SubscriptionPlansPage> {
  final SubscriptionService _subscriptionService = SubscriptionService();
  bool _isStartingCheckout = false;

  static const List<_FeatureRow> _features = [
    _FeatureRow('AI companion chat'),
    _FeatureRow('Mood tracking & journaling'),
    _FeatureRow('Community posts & activities'),
    _FeatureRow('Daily affirmations'),
    _FeatureRow('1-on-1 chat with a Listener', inFree: false),
    _FeatureRow('Guided activity paths', inFree: false),
  ];

  Future<void> _startCheckout() async {
    setState(() => _isStartingCheckout = true);
    try {
      await _subscriptionService.startCheckout();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to start payment: $e')));
    } finally {
      if (mounted) setState(() => _isStartingCheckout = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Image.asset('assets/images/back.png', height: 24, width: 24),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Mindly Premium',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              const Text(
                'See what changes with Premium',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Compare your current access with what unlocks after subscribing.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppCard.decoration(),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Expanded(flex: 3, child: SizedBox()),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'Free',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white60,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'Premium',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF9FE7D3),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: Colors.white.withValues(alpha: 0.12)),
                    for (final feature in _features) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              feature.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Center(
                              child: _FeatureMark(included: feature.inFree),
                            ),
                          ),
                          const Expanded(
                            flex: 2,
                            child: Center(
                              child: _FeatureMark(
                                included: true,
                                highlighted: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (feature != _features.last)
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isStartingCheckout ? null : _startCheckout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF112650),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    _isStartingCheckout
                        ? 'Opening checkout...'
                        : 'Subscribe with Stripe',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Maybe later',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureMark extends StatelessWidget {
  final bool included;
  final bool highlighted;

  const _FeatureMark({required this.included, this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    if (!included) {
      return Icon(
        Icons.remove_rounded,
        color: Colors.white.withValues(alpha: 0.3),
        size: 18,
      );
    }

    return Icon(
      Icons.check_rounded,
      color: highlighted ? const Color(0xFF9FE7D3) : Colors.white70,
      size: 18,
    );
  }
}
