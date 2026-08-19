import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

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
          backgroundColor: context.colors.dialogSurface,
          title: Row(
            children: [
              Expanded(
 child: Text(title, style: TextStyle(color: context.colors.ink)),
              ),
              IconButton(
 icon: Icon(Icons.close, color: context.colors.ink.withValues(alpha: 0.54)),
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
                    color: context.colors.ink.withValues(alpha: 0.68),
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
 style: TextStyle(color: context.colors.ink),
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Optional comment...',
 hintStyle: TextStyle(color: context.colors.ink.withValues(alpha: 0.38)),
                  filled: true,
                  fillColor: context.colors.ink.withValues(alpha: 0.08),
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
 child: Text(submitLabel, style: TextStyle(color: context.colors.ink)),
            ),
          ],
        );
      },
    ),
  ).whenComplete(remarkController.dispose);
}
