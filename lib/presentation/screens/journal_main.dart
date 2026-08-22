import 'package:flutter/material.dart';

import '../../controllers/journal_controller.dart';
import '../../models/journal.dart';

import '../../theme/app_theme.dart';
import '../../widgets/gradient_background.dart';
import '../../widgets/bottom_nav_bar.dart';
import '../../widgets/notification_bell_button.dart';
import '../../widgets/profile_menu_button.dart';

import 'journal_detail.dart';

/// Index 0 is a placeholder so `_monthNames[date.month]` maps directly.
const List<String> _monthNames = [
  '',
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// One month's worth of entries, rendered under a single "Month Year"
/// header. Months with no entries never become a group, so they simply
/// don't appear in the list.
class _JournalMonthGroup {
  final String label;
  final List<JournalModel> journals;

  /// True only for the current month, when today has no entry yet -- the
  /// "Still empty..." prompt belongs under that month's header.
  final bool showTodayPlaceholder;

  const _JournalMonthGroup({
    required this.label,
    required this.journals,
    required this.showTodayPlaceholder,
  });
}

class JournalMainPage extends StatefulWidget {
  const JournalMainPage({super.key});

  @override
  State<JournalMainPage> createState() => _JournalMainPageState();
}

class _JournalMainPageState extends State<JournalMainPage> {
  final JournalController _controller = JournalController();

  bool _isLoading = true;
  List<JournalModel> _journals = [];

  final Set<String> _selectedJournalIds = {};

  bool get _selectionMode => _selectedJournalIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadJournals();
  }

  Future<void> _loadJournals() async {
    final journals = await _controller.getJournals();

    if (!mounted) return;

    setState(() {
      _journals = journals;
      _isLoading = false;
    });
  }

  Future<void> _openJournalDetail({JournalModel? journal}) async {
    final shouldRefresh = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => JournalDetailPage(journal: journal)),
    );

    if (shouldRefresh == true) {
      _loadJournals();
    }
  }

  void _toggleJournalSelection(String journalId) {
    setState(() {
      if (_selectedJournalIds.contains(journalId)) {
        _selectedJournalIds.remove(journalId);
      } else {
        _selectedJournalIds.add(journalId);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedJournalIds.clear();
    });
  }

  Future<void> _confirmDeleteSelected() async {
    final count = _selectedJournalIds.length;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogSurface,
        title: Text(
          'Delete Journals',
          style: TextStyle(
            color: context.colors.ink,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to delete $count selected journal(s)?',
          style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: context.colors.ink.withValues(alpha: 0.54),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Delete',
              style: TextStyle(
                color: context.colors.danger,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final error = await _controller.deleteMultipleJournals(
      _selectedJournalIds.toList(),
    );

    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    setState(() {
      _selectedJournalIds.clear();
      _isLoading = true;
    });

    await _loadJournals();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _hasJournalToday() {
    final today = DateTime.now();

    return _journals.any((journal) {
      final createdAt = journal.createdAt;
      if (createdAt == null) return false;

      return _isSameDay(createdAt.toLocal(), today);
    });
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();

    return '${localDate.day} ${_monthNames[localDate.month]}';
  }

  /// Buckets the loaded entries into month groups, newest month first.
  /// Entry order within a month is left exactly as the repository returned
  /// it, so this only adds headers -- it never reshuffles the list.
  List<_JournalMonthGroup> _buildMonthGroups() {
    final grouped = <int, List<JournalModel>>{};

    for (final journal in _journals) {
      final date = (journal.createdAt ?? DateTime.now()).toLocal();
      // year * 100 + month sorts chronologically as a plain int.
      grouped.putIfAbsent(date.year * 100 + date.month, () => []).add(journal);
    }

    final showTodayPlaceholder = !_hasJournalToday();
    final now = DateTime.now();
    final currentKey = now.year * 100 + now.month;

    // The "Still empty..." prompt is today's entry, so the current month
    // needs a group even when it has no saved entries yet.
    if (showTodayPlaceholder) {
      grouped.putIfAbsent(currentKey, () => []);
    }

    final keys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return [
      for (final key in keys)
        _JournalMonthGroup(
          label: '${_monthNames[key % 100]} ${key ~/ 100}',
          journals: grouped[key]!,
          showTodayPlaceholder: showTodayPlaceholder && key == currentKey,
        ),
    ];
  }

  BoxDecoration _cardDecoration({bool selected = false}) {
    final base = AppCard.decoration(context, emphasized: selected);
    if (!selected) return base;
    return base.copyWith(
      border: Border.all(color: context.colors.ink, width: 2),
    );
  }

  TextStyle get _cardTitleStyle {
    return TextStyle(
      color: context.colors.ink,
      fontSize: 18,
      fontWeight: FontWeight.bold,
    );
  }

  TextStyle get _cardBodyStyle {
    return TextStyle(
      color: context.colors.ink.withValues(alpha: 0.72),
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );
  }

  Widget _monthHeader(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        label,
        style: TextStyle(
          color: context.colors.ink.withValues(alpha: 0.60),
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _todayPlaceholderCard() {
    return GestureDetector(
      onTap: _selectionMode ? null : () => _openJournalDetail(),
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        padding: const EdgeInsets.all(20),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_formatDate(DateTime.now()), style: _cardTitleStyle),
            const SizedBox(height: 8),
            Text("Still empty...", style: _cardBodyStyle),
          ],
        ),
      ),
    );
  }

  Widget _journalCard(JournalModel journal) {
    final isSelected = _selectedJournalIds.contains(journal.id);

    return GestureDetector(
      onLongPress: () => _toggleJournalSelection(journal.id),
      onTap: () {
        if (_selectionMode) {
          _toggleJournalSelection(journal.id);
        } else {
          _openJournalDetail(journal: journal);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        padding: const EdgeInsets.all(20),
        decoration: _cardDecoration(selected: isSelected),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_selectionMode) ...[
              Icon(
                isSelected ? Icons.check_circle : Icons.circle_outlined,
                color: isSelected
                    ? context.colors.ink
                    : context.colors.ink.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDate(journal.createdAt ?? DateTime.now()),
                    style: _cardTitleStyle,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    journal.title?.trim().isNotEmpty == true
                        ? journal.title!
                        : 'Untitled Journal',
                    style: _cardTitleStyle.copyWith(fontSize: 16),
                  ),
                  if (journal.emotion != null &&
                      journal.emotion!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Mood: ${journal.emotion}',
                      style: _cardBodyStyle.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroupedJournalList() {
    final groups = _buildMonthGroups();
    final children = <Widget>[];

    for (var i = 0; i < groups.length; i++) {
      final group = groups[i];

      // Extra breathing room between months (cards already carry a
      // bottom margin, so the first header doesn't need it).
      if (i > 0) children.add(const SizedBox(height: 10));

      children.add(_monthHeader(group.label));
      if (group.showTodayPlaceholder) children.add(_todayPlaceholderCard());
      children.addAll(group.journals.map(_journalCard));
    }

    return children;
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: MainTabSwipeWrapper(
        currentIndex: 1,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: _selectionMode
                ? Text(
                    '${_selectedJournalIds.length} selected',
                    style: TextStyle(color: context.colors.ink),
                  )
                : Text(
                    'Journal',
                    style: TextStyle(
                      color: context.colors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
            leading: _selectionMode
                ? IconButton(
                    icon: Icon(Icons.close, color: context.colors.ink),
                    onPressed: _clearSelection,
                  )
                : null,
            actions: [
              if (_selectionMode)
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: _confirmDeleteSelected,
                )
              else ...const [NotificationBellButton(), ProfileMenuButton()],
            ],
          ),
          bottomNavigationBar: BottomNavBar(currentIndex: 1),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 100),
                  children: [
                    Text(
                      "Let's start journalling!",
                      style: TextStyle(
                        color: context.colors.ink,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),

                    ..._buildGroupedJournalList(),
                  ],
                ),
        ),
      ),
    );
  }
}
