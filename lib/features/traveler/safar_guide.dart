import 'package:flutter/material.dart';

import '../../core/widgets/safar_photo.dart';
import 'travel_data_api.dart';

class SafarGuideTab extends StatefulWidget {
  const SafarGuideTab({
    super.key,
    required this.onSave,
    required this.onPackage,
    this.ask,
  });
  final ValueChanged<String> onSave;
  final void Function(String ownerUid, String packageId) onPackage;
  final Future<Map<String, dynamic>> Function(
    String message,
    List<Map<String, String>> history,
  )?
  ask;
  @override
  State<SafarGuideTab> createState() => _SafarGuideTabState();
}

class _SafarGuideTabState extends State<SafarGuideTab> {
  final _input = TextEditingController(), _scroll = ScrollController();
  final List<({bool user, String text, List<Map<String, dynamic>> packages})>
  _messages = [];
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients)
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
  });
  Future<void> _send([String? suggested]) async {
    final message = (suggested ?? _input.text).trim();
    if (message.isEmpty || _busy) return;
    final history = _messages
        .skip((_messages.length - 6).clamp(0, _messages.length))
        .map(
          (m) => {
            'role': m.user ? 'user' : 'assistant',
            'content': m.text.length > 1200
                ? m.text.substring(0, 1200)
                : m.text,
          },
        )
        .toList();
    setState(() {
      _messages.add((user: true, text: message, packages: []));
      _input.clear();
      _busy = true;
      _error = null;
    });
    _bottom();
    try {
      final data = widget.ask != null
          ? await widget.ask!(message, history)
          : await TravelDataApi().post('/v1/guide/chat', {
              'message': message,
              'history': history,
            });
      if (!mounted) return;
      setState(
        () => _messages.add((
          user: false,
          text: data['reply'] as String,
          packages: (data['packages'] as List? ?? [])
              .map((p) => Map<String, dynamic>.from(p as Map))
              .toList(),
        )),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _bottom();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: [c.primaryContainer, c.surfaceContainerLow],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.explore_outlined, color: c.primary, size: 32),
                    const SizedBox(height: 12),
                    Text(
                      'Your next trip starts here.',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tell me your budget, interests, dates and who’s coming. I’ll help you plan and find matching packages on Safar.',
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Icon(Icons.verified_user_outlined, size: 15),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'AI guidance · Live Safar package search',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_messages.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final prompt in [
                        'A mountain trip under PKR 50,000 per person',
                        'Plan a family trip for 4 people',
                        'Which Safar packages are available?',
                      ])
                        ActionChip(
                          label: Text(prompt),
                          avatar: const Icon(Icons.north_east, size: 15),
                          onPressed: () => _send(prompt),
                        ),
                    ],
                  ),
                ),
              for (final m in _messages)
                Align(
                  alignment: m.user
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 560),
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: m.user ? c.primary : c.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!m.user)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Safar Guide',
                              style: TextStyle(
                                color: c.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        SelectableText(
                          m.text,
                          style: TextStyle(
                            color: m.user ? c.onPrimary : c.onSurface,
                            height: 1.5,
                          ),
                        ),
                        for (final p in m.packages)
                          Card.outlined(
                            margin: const EdgeInsets.only(top: 12),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => widget.onPackage(
                                p['ownerUid'] as String,
                                p['packageId'] as String,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SafarPhoto(
                                    p['image'] as String? ?? '',
                                    height: 128,
                                    fit: BoxFit.cover,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '[${p['key']}] ${p['name']}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          '${p['destination']} · ${p['provider']}',
                                        ),
                                        const SizedBox(height: 7),
                                        Text(
                                          'PKR ${p['price']} / person',
                                          style: TextStyle(
                                            color: c.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        const Text('View package →'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (!m.user)
                          TextButton.icon(
                            onPressed: () {
                              widget.onSave(m.text);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Guidance saved to your trip plans.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.bookmark_add_outlined,
                              size: 17,
                            ),
                            label: const Text('Save Plan'),
                          ),
                      ],
                    ),
                  ),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Guide is checking Safar packages and planning your trip…',
                        ),
                      ),
                    ],
                  ),
                ),
              if (_error != null)
                Card.outlined(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_error!, style: TextStyle(color: c.error)),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () {
                                  final last = _messages
                                      .lastWhere((m) => m.user)
                                      .text;
                                  setState(() => _messages.removeLast());
                                  _send(last);
                                },
                          child: const Text('Try Again'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1500,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Ask about your trip…',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                IconButton.filled(
                  tooltip: 'Ask Guide',
                  onPressed: _busy ? null : () => _send(),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
