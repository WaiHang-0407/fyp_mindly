import 'package:flutter/material.dart';

class RatingResult {
  final int rating;
  final String? remark;

  const RatingResult({required this.rating, this.remark});
}

Future<RatingResult?> showRatingDialog(
  BuildContext context, {
  required String title,
  String? subtitle,
  int initialRating = 0,
  String? initialRemark,
  String submitLabel = 'Submit',
}) {
  int selectedRating = initialRating;
  final remarkController = TextEditingController(text: initialRemark ?? '');

  return showDialog<RatingResult>(
    context: context,
    barrierDismissible: true,
    builder: (_) => StatefulBuilder(
      builder: (context, setDialogState) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A2340),
          title: Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(color: Colors.white)),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white54),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (subtitle != null) ...[
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.68),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starNumber = index + 1;
                  return IconButton(
                    onPressed: () {
                      setDialogState(() => selectedRating = starNumber);
                    },
                    icon: Icon(
                      selectedRating >= starNumber
                          ? Icons.star
                          : Icons.star_border,
                      color: Colors.amber,
                      size: 34,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: remarkController,
                style: const TextStyle(color: Colors.white),
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Optional comment...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.08),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: selectedRating == 0
                  ? null
                  : () => Navigator.pop(
                      context,
                      RatingResult(
                        rating: selectedRating,
                        remark: remarkController.text.trim().isEmpty
                            ? null
                            : remarkController.text.trim(),
                      ),
                    ),
              child: Text(submitLabel, style: const TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    ),
  ).whenComplete(remarkController.dispose);
}
