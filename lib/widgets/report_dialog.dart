import 'package:flutter/material.dart';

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
        backgroundColor: const Color(0xFF1A2340),
        title: Text(title, style: const TextStyle(color: Colors.white)),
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
                        color: isSelected ? Colors.white : Colors.white54,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          r,
                          style: const TextStyle(
                            color: Colors.white70,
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
                style: const TextStyle(color: Colors.white),
                maxLines: 3,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: 'Type your reason...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  enabledBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Colors.white24),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Colors.white70),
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
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white54),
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
            child: const Text(
              'Submit',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    ),
  ).whenComplete(otherReasonController.dispose);
}
