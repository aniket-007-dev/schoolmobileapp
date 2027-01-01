import 'package:flutter/material.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';

/// Pieces shared by the My Insights and My Portfolio screens.

/// The student's initials, name and class, shown at the top of both screens.
class StudentHeaderCard extends StatelessWidget {
  const StudentHeaderCard({super.key, required this.student});

  final StudentSummary student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ids = [
      if (student.admissionNo.isNotEmpty) 'Adm. ${student.admissionNo}',
      if (student.rollNumber.isNotEmpty) 'Roll ${student.rollNumber}',
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: Text(student.initials, style: theme.textTheme.titleMedium),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(student.fullName, style: theme.textTheme.titleMedium),
                  if (student.classLine.isNotEmpty)
                    Text(
                      student.classLine,
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  if (ids.isNotEmpty)
                    Text(
                      ids,
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colour for a portfolio category, taken from the theme.
Color portfolioCategoryColor(ColorScheme colors, String category) => switch (category) {
      'ACADEMIC' => colors.primary,
      'ACHIEVEMENT' => colors.tertiary,
      'ACTIVITY' => colors.secondary,
      'ATTENDANCE' => colors.error,
      _ => colors.outline,
    };

IconData portfolioCategoryIcon(String category) => switch (category) {
      'ACADEMIC' => Icons.school_outlined,
      'ACHIEVEMENT' => Icons.emoji_events_outlined,
      'ACTIVITY' => Icons.sports_soccer_outlined,
      'ATTENDANCE' => Icons.how_to_reg_outlined,
      _ => Icons.sticky_note_2_outlined,
    };
