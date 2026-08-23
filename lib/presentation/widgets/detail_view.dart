import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared shell for the "click a row, see a big dialog with details" pattern
/// used throughout the admin console (user details, report details, post
/// details, activity log details, community user profile...). Every one of
/// these used to hand-roll its own AlertDialog with a fixed pixel
/// width/height (760x700, 820x720, ...) — this version scales with the
/// available screen instead, so it doesn't feel cramped on a small window or
/// oddly small on a large one.
class DetailDialogShell extends StatelessWidget {
  const DetailDialogShell({
    super.key,
    required this.child,
    this.actions,
    this.maxWidth = 820,
    this.maxHeight = 760,
  });

  final Widget child;
  final List<Widget>? actions;
  final double maxWidth;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final width = maxWidth < screenSize.width * 0.92
        ? maxWidth
        : screenSize.width * 0.92;
    final height = maxHeight < screenSize.height * 0.88
        ? maxHeight
        : screenSize.height * 0.88;

    return AlertDialog(
      backgroundColor: const Color(0xFFF8FBF9),
      contentPadding: EdgeInsets.zero,
      content: SizedBox(
        width: width,
        height: height,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: child,
        ),
      ),
      actions: actions,
    );
  }
}

/// A dialog's title row: optional leading avatar/icon, title + subtitle, and
/// trailing badges — the header shape shared by every detail dialog.
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing = const [],
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF17201D),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: Color(0xFF66736F),
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        for (final badge in trailing) ...[const SizedBox(width: 8), badge],
      ],
    );
  }
}

/// A titled white card grouping related fields — the "Log" / "Post
/// Details" / "Resolution" style section used across every detail dialog.
class DetailSection extends StatelessWidget {
  const DetailSection({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF17201D),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

/// A single label-over-value fact chip, optionally copyable — replaces the
/// near-identical _MetaPill / _InfoPill / _ProfileInfoPill that used to be
/// redefined per file.
class DetailPill extends StatelessWidget {
  const DetailPill({
    super.key,
    required this.label,
    required this.value,
    this.copyable = false,
  });

  final String label;
  final String value;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 130),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBF9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF66736F),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF17201D),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (copyable) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _copyToClipboard(context, value),
                  borderRadius: BorderRadius.circular(4),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.copy_outlined,
                      size: 14,
                      color: Color(0xFF66736F),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

void _copyToClipboard(BuildContext context, String value) {
  Clipboard.setData(ClipboardData(text: value));
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Copied to clipboard.'),
      duration: Duration(seconds: 1),
    ),
  );
}
