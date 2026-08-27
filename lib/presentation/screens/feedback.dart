import 'package:flutter/material.dart';

import '../../controllers/feedback_controller.dart';
import '../../models/app_feedback.dart';

class FeedbackPage extends StatefulWidget {
  FeedbackPage({super.key, FeedbackController? controller})
    : controller = controller ?? FeedbackController();

  final FeedbackController controller;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    widget.controller.loadFeedback();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  void _handleControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Feedback',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF17201D),
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'App feedback submitted by patients and listeners.',
                        style: TextStyle(
                          color: Color(0xFF66736F),
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: controller.isLoading
                      ? null
                      : controller.loadFeedback,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (controller.errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(
                controller.errorMessage!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 22),
            Expanded(
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
                child: controller.isLoading && controller.feedback.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : controller.feedback.isEmpty
                    ? const Center(child: Text('No feedback submitted yet.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: controller.feedback.length,
                        separatorBuilder: (_, __) => const Divider(height: 24),
                        itemBuilder: (context, index) =>
                            _FeedbackRow(feedback: controller.feedback[index]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackRow extends StatelessWidget {
  const _FeedbackRow({required this.feedback});

  final AppFeedback feedback;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: const Color(0xFFBFE8D8),
          child: Text(
            (feedback.userName?.isNotEmpty == true
                    ? feedback.userName!
                    : '?')[0]
                .toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF14211D),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      feedback.userName?.isNotEmpty == true
                          ? feedback.userName!
                          : 'Unknown user',
                      style: const TextStyle(
                        color: Color(0xFF17201D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _RatingStars(rating: feedback.rating),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (feedback.role != null && feedback.role!.isNotEmpty)
                    _InfoChip(feedback.role!),
                  _InfoChip(_formatDate(feedback.createdAt)),
                ],
              ),
              if (feedback.message != null &&
                  feedback.message!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  feedback.message!,
                  style: const TextStyle(
                    color: Color(0xFF3C4744),
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime? value) {
    if (value == null) return '-';
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }
}

class _RatingStars extends StatelessWidget {
  const _RatingStars({required this.rating});

  final int rating;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        return Icon(
          index < rating ? Icons.star : Icons.star_border,
          color: Colors.amber,
          size: 16,
        );
      }),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F3),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF66736F),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
