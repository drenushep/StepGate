import 'package:material_ui/material_ui.dart';

/// Shows tool data field by field, with exact values.
class ArgumentList extends StatelessWidget {
  const ArgumentList({required this.data, this.asAdditions = false, super.key});

  final Object? data;

  /// Marks every line as new, like a diff.
  final bool asAdditions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fields = switch (data) {
      final Map<String, Object?> map => map,
      final other => {'value': other},
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(:key, :value) in fields.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    asAdditions ? '+ $key' : key,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    formatValue(value),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: asAdditions ? FontWeight.w600 : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Lists take one line per item. Text is never shortened.
String formatValue(Object? value) => switch (value) {
  null => 'none',
  List<Object?>(isEmpty: true) => 'none',
  final List<Object?> items => items.map(formatValue).join('\n'),
  final Map<String, Object?> map => map.values.map(formatValue).join(', '),
  _ => '$value',
};
