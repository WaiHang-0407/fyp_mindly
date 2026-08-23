import 'package:flutter/material.dart';

/// Must match the `mood` CHECK constraint on `daily_moods` exactly, since
/// suggestion matching does an array-contains lookup against these strings.
const List<String> kMoodOptions = ['Low', 'Fine', 'Calm', 'Happy', 'Energetic'];

class MoodTagSelector extends StatelessWidget {
  const MoodTagSelector({
    super.key,
    required this.selectedMoods,
    required this.onChanged,
  });

  final Set<String> selectedMoods;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Suggest for moods (optional)',
          style: TextStyle(
            color: Color(0xFF17201D),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Patients with a matching recent mood check-in may see this in '
          'their daily suggestions.',
          style: TextStyle(color: Color(0xFF66736F), fontSize: 11),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mood in kMoodOptions)
              FilterChip(
                label: Text(mood),
                selected: selectedMoods.contains(mood),
                onSelected: (isSelected) {
                  final next = Set<String>.of(selectedMoods);
                  if (isSelected) {
                    next.add(mood);
                  } else {
                    next.remove(mood);
                  }
                  onChanged(next);
                },
              ),
          ],
        ),
      ],
    );
  }
}

class MoodTagChips extends StatelessWidget {
  const MoodTagChips({super.key, required this.moodTags});

  final List<String> moodTags;

  @override
  Widget build(BuildContext context) {
    if (moodTags.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final mood in moodTags)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF3FF),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              mood,
              style: const TextStyle(
                color: Color(0xFF4256A6),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
