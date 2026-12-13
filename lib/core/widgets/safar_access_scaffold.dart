import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/safar_tokens.dart';
import 'safar_photo.dart';

class SafarAccessScaffold extends StatelessWidget {
  const SafarAccessScaffold({
    super.key,
    required this.title,
    required this.photo,
    required this.body,
    this.bottomNavigationBar,
  });

  final String title;
  final String photo;
  final Widget body;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        SafarPhoto(photo),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xA2092D2E), Color(0x26092D2E), Color(0xFF092D2E)],
              stops: [0, .32, 1],
            ),
          ),
        ),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(title),
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(color: Colors.white),
            systemOverlayStyle: SystemUiOverlayStyle.light,
          ),
          body: body,
          bottomNavigationBar: bottomNavigationBar,
        ),
      ],
    );
  }
}

class SafarAccessPanel extends StatelessWidget {
  const SafarAccessPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      elevation: 6,
      shadowColor: const Color(0x70092D2E),
      borderRadius: BorderRadius.circular(SafarCorners.feature),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: child,
      ),
    );
  }
}

class SafarPasswordField extends StatefulWidget {
  const SafarPasswordField({
    super.key,
    this.controller,
    this.label = 'Password',
    this.validator,
    this.isNew = false,
  });

  final TextEditingController? controller;
  final String label;
  final FormFieldValidator<String>? validator;
  final bool isNew;

  @override
  State<SafarPasswordField> createState() => _SafarPasswordFieldState();
}

class _SafarPasswordFieldState extends State<SafarPasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: !_visible,
    enableSuggestions: false,
    autocorrect: false,
    autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
    decoration: InputDecoration(
      labelText: widget.label,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: _visible ? 'Hide ${widget.label.toLowerCase()}' : 'Show ${widget.label.toLowerCase()}',
        icon: Icon(_visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
        onPressed: () => setState(() => _visible = !_visible),
      ),
    ),
    validator: widget.validator,
  );
}
