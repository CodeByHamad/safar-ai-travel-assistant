import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class SafarSearchField extends StatelessWidget {
  const SafarSearchField({
    super.key,
    required this.controller,
    required this.placeholder,
    required this.onChanged,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String placeholder;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CupertinoSearchTextField(
      controller: controller,
      placeholder: placeholder,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      onSuffixTap: () {
        controller.clear();
        onChanged('');
      },
      backgroundColor: colors.surface,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      style: Theme.of(context).textTheme.bodyLarge
          ?.copyWith(color: colors.onSurface),
      placeholderStyle: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: colors.onSurfaceVariant),
      itemColor: colors.onSurfaceVariant,
      prefixInsets: const EdgeInsets.only(left: 14),
      suffixInsets: const EdgeInsets.only(right: 12),
    );
  }
}
