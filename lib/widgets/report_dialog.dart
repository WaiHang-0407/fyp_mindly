import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

Future<String?> showReportReasonDialog(
  BuildContext context, {
  required String title,
  List<String> reasons = const [
    'Inappropriate content',
    'Misleading information',
    'Spam',
    'Other',
  ],
}) {
  String? selected;
  final otherReasonController = TextEditingController();

  return showDialog<String>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        backgroundColor: context.colors.dialogSurface,
 title: Text(title, style: TextStyle(color: context.colors.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...reasons.map((r) {
              final isSelected = selected == r;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setS(() => selected = r),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: isSelected ? context.colors.ink : context.colors.ink.withValues(alpha: 0.54),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          r,
 style: TextStyle(
                            color: context.colors.ink.withValues(alpha: 0.70),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (selected == 'Other') ...[
              const SizedBox(height: 8),
              TextField(
                controller: otherReasonController,
 style: TextStyle(color: context.colors.ink),
                maxLines: 3,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: 'Type your reason...',
 hintStyle: TextStyle(color: context.colors.ink.withValues(alpha: 0.38)),
                  enabledBorder: OutlineInputBorder(
 borderSide: BorderSide(color: context.colors.ink.withValues(alpha: 0.24)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  focusedBorder: OutlineInputBorder(
 borderSide: BorderSide(color: context.colors.ink.withValues(alpha: 0.70)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
                onChanged: (_) => setS(() {}),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
 child: Text(
              'Cancel',
              style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54)),
            ),
          ),
          TextButton(
            onPressed:
                selected == null ||
                    (selected == 'Other' &&
                        otherReasonController.text.trim().isEmpty)
                ? null
                : () {
                    final reason = selected == 'Other'
                        ? otherReasonController.text.trim()
                        : selected!;
                    Navigator.pop(context, reason);
                  },
 child: Text(
              'Submit',
              style: TextStyle(color: context.colors.danger),
            ),
          ),
        ],
      ),
    ),
  ).whenComplete(otherReasonController.dispose);
}
