import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';
import 'owner_front_desk.dart';

Future<void> openMaintenance(
  BuildContext context,
  DemoProperty property,
  DemoBookingRepository repository, {
  String? roomId,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => _MaintenancePage(
      property: property,
      repository: repository,
      roomId: roomId,
    ),
  ),
);

enum _MaintenanceStatus {
  overdue('Past due'),
  active('In progress'),
  scheduled('Scheduled'),
  completed('Completed');

  const _MaintenanceStatus(this.label);
  final String label;
}

class _MaintenancePage extends StatefulWidget {
  const _MaintenancePage({
    required this.property,
    required this.repository,
    this.roomId,
  });

  final DemoProperty property;
  final DemoBookingRepository repository;
  final String? roomId;

  @override
  State<_MaintenancePage> createState() => _MaintenancePageState();
}

class _MaintenancePageState extends State<_MaintenancePage> {
  _MaintenanceStatus? _filter;
  DemoProperty get property => widget.property;

  _MaintenanceStatus _status(MaintenanceBlock block, DateTime now) =>
      block.completedAt != null
      ? _MaintenanceStatus.completed
      : now.isBefore(block.start)
      ? _MaintenanceStatus.scheduled
      : now.isBefore(block.expectedEnd)
      ? _MaintenanceStatus.active
      : _MaintenanceStatus.overdue;

  void _edit(BuildContext context, [MaintenanceBlock? block]) =>
      openMaintenanceEditor(
        context,
        property,
        widget.repository,
        block: block,
        roomId: widget.roomId,
      );

  Future<void> _complete(BuildContext context, MaintenanceBlock block) async {
    final complete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Complete maintenance?'),
        content: Text('Release ${block.units} room(s) back to the inventory.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Complete'),
          ),
        ],
      ),
    );
    if (context.mounted && complete == true) {
      try {
        await property.completeMaintenance(block);
      } catch (_) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Maintenance could not be updated. Try again.'),
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Maintenance')),
    body: ListenableBuilder(
      listenable: property,
      builder: (context, child) {
        final now = DateTime.now();
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final groups = {
          for (final status in _MaintenanceStatus.values)
            status: <MaintenanceBlock>[],
        };
        final rooms = {for (final room in property.rooms) room.id: room.name};
        for (final block in property.maintenance) {
          if (widget.roomId == null || block.room == widget.roomId) {
            groups[_status(block, now)]!.add(block);
          }
        }
        final visible = [
          for (final status in _MaintenanceStatus.values)
            if (_filter == null || status == _filter) ...groups[status]!,
        ];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              margin: EdgeInsets.zero,
              color: colors.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rooms[widget.roomId] ?? 'Property maintenance',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${groups[_MaintenanceStatus.active]!.fold<int>(0, (sum, block) => sum + block.units)} rooms blocked now',
                      style: TextStyle(color: colors.onPrimaryContainer),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _edit(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Add maintenance block'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _filter == null,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                for (final status in _MaintenanceStatus.values)
                  ChoiceChip(
                    label: Text('${status.label} (${groups[status]!.length})'),
                    selected: _filter == status,
                    onSelected: (_) => setState(() => _filter = status),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (visible.isEmpty)
              ListTile(
                leading: Icon(Icons.build_outlined),
                title: Text(
                  _filter == null
                      ? 'No maintenance blocks'
                      : 'No ${_filter!.label.toLowerCase()} blocks',
                ),
              ),
            for (final block in visible)
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.build_circle_outlined,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              block.reason,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          Chip(
                            label: Text(_status(block, now).label),
                            backgroundColor:
                                _status(block, now) ==
                                    _MaintenanceStatus.overdue
                                ? colors.errorContainer
                                : colors.secondaryContainer,
                          ),
                        ],
                      ),
                      Text(
                        '${rooms[block.room] ?? 'Room listing unavailable'} · ${block.units} room(s)',
                        style: theme.textTheme.labelLarge,
                      ),
                      const Divider(),
                      Text('Start: ${ownerDateTime(context, block.start)}'),
                      Text(
                        'Expected completion: ${ownerDateTime(context, block.expectedEnd)}',
                      ),
                      if (block.completedAt case final completed?)
                        Text('Completed: ${ownerDateTime(context, completed)}'),
                      if (block.notes.isNotEmpty) Text(block.notes),
                      if (block.completedAt == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () => _edit(context, block),
                                child: const Text('Edit Block'),
                              ),
                              FilledButton(
                                onPressed: () => _complete(context, block),
                                child: const Text('Complete Maintenance'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

Future<void> openMaintenanceEditor(
  BuildContext context,
  DemoProperty property,
  DemoBookingRepository repository, {
  MaintenanceBlock? block,
  String? roomId,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => _MaintenanceEditor(
      property: property,
      repository: repository,
      block: block,
      roomId: roomId,
    ),
  ),
);

class _MaintenanceEditor extends StatefulWidget {
  const _MaintenanceEditor({
    required this.property,
    required this.repository,
    this.block,
    this.roomId,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;
  final MaintenanceBlock? block;
  final String? roomId;

  @override
  State<_MaintenanceEditor> createState() => _MaintenanceEditorState();
}

class _MaintenanceEditorState extends State<_MaintenanceEditor> {
  final _form = GlobalKey<FormState>();
  static const _reasons = [
    'Renovation',
    'Plumbing inspection',
    'Electrical repair',
    'Cleaning',
    'Furniture replacement',
    'General maintenance',
  ];
  late String? _room =
      widget.block?.room ??
      widget.roomId ??
      widget.property.rooms.firstOrNull?.id;
  late String _reason = widget.block?.reason ?? _reasons.first;
  late DateTime _start = widget.block?.start ?? DateTime.now();
  late DateTime _end =
      widget.block?.expectedEnd ?? DateTime.now().add(const Duration(days: 1));
  late final _units = TextEditingController(
    text: (widget.block?.units ?? 1).toString(),
  );
  late final _notes = TextEditingController(text: widget.block?.notes);
  late final _cost = TextEditingController(
    text: (widget.block?.cost ?? 0).toString(),
  );

  @override
  void dispose() {
    _units.dispose();
    _notes.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _room == null) return;
    final saved = await widget.property.saveMaintenance(
      MaintenanceBlock(
        id:
            widget.block?.id ??
            'maintenance-${DateTime.now().microsecondsSinceEpoch}',
        room: _room!,
        units: int.parse(_units.text.trim()),
        reason: _reason,
        start: _start,
        expectedEnd: _end,
        notes: _notes.text.trim(),
        cost: int.tryParse(_cost.text.trim()) ?? 0,
      ),
      widget.repository,
    );
    if (saved) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Check the dates and room count. A block cannot displace committed reservations.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.block == null
            ? 'Add Maintenance Block'
            : 'Edit Maintenance Block',
      ),
    ),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Rooms and reason',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _room,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Room type'),
            items: [
              for (final room in widget.property.rooms)
                DropdownMenuItem(value: room.id, child: Text(room.name)),
            ],
            onChanged: widget.roomId == null
                ? (value) => setState(() => _room = value)
                : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _units,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Affected rooms'),
            validator: (text) => (int.tryParse((text ?? '').trim()) ?? 0) <= 0
                ? 'Enter a valid room count'
                : null,
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _reason,
            decoration: const InputDecoration(labelText: 'Reason'),
            items: [
              for (final reason in _reasons)
                DropdownMenuItem(value: reason, child: Text(reason)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _reason = value);
            },
          ),
          const SizedBox(height: 18),
          Text('Schedule', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final (label, value, start) in [
            ('Start', _start, true),
            ('Expected end', _end, false),
          ])
            OutlinedButton.icon(
              icon: const Icon(Icons.event_outlined),
              label: Text('$label: ${ownerDateTime(context, value)}'),
              onPressed: () async {
                final date = await pickOwnerDateTime(context, value);
                if (date == null || !mounted) return;
                setState(() {
                  if (start) {
                    _start = date;
                  } else {
                    _end = date;
                  }
                });
              },
            ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _cost,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Cost (PKR, optional)',
            ),
            validator: (value) => (int.tryParse((value ?? '').trim()) ?? -1) < 0
                ? 'Enter a valid non-negative cost'
                : null,
          ),
        ],
      ),
    ),
    bottomNavigationBar: Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 3,
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: _room == null ? null : _save,
          icon: const Icon(Icons.check),
          label: const Text('Save Block'),
        ),
      ),
    ),
  );
}
