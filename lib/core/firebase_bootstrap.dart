import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../firebase_options.dart';
import 'theme/safar_theme.dart';
import 'widgets/safar_logo.dart';

/// Renders a first frame before Firebase initialization and keeps retries usable.
class FirebaseBootstrap extends StatefulWidget {
  const FirebaseBootstrap({
    super.key,
    required this.appBuilder,
    this.initialize,
    this.timeout = const Duration(seconds: 15),
  });
  final WidgetBuilder appBuilder;
  final Future<void> Function()? initialize;
  final Duration timeout;
  @override
  State<FirebaseBootstrap> createState() => _FirebaseBootstrapState();
}

class _FirebaseBootstrapState extends State<FirebaseBootstrap> {
  Future<void>? _initialization;
  late Future<void> _loading = _attempt();
  Future<void> _initialize() async {
    if (Firebase.apps.isEmpty)
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
  }

  Future<void> _attempt() {
    final work = _initialization ??=
        Future<void>.sync(widget.initialize ?? _initialize)
            .catchError((Object error, StackTrace stack) {
              _initialization = null;
              Error.throwWithStackTrace(error, stack);
            });
    return work.timeout(widget.timeout);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError)
        return widget.appBuilder(context);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: safarTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SafarLogo(height: 52),
                  const SizedBox(height: 28),
                  if (snapshot.hasError) ...[
                    const Text(
                      'Safar could not connect. Check your internet connection and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () => setState(() {
                        _loading = _attempt();
                      }),
                      child: const Text('Retry'),
                    ),
                  ] else ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 18),
                    const Text('Starting Safar…'),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
