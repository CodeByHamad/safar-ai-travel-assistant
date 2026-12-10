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

class _MaintenancePage extends StatelessWidget {
  const _MaintenancePage({
    required this.property,
    required this.repository,
    this.roomId,
  });

  final DemoProperty property;
  final DemoBookingRepository repository;
  final String? roomId;

  void _edit(BuildContext context, [MaintenanceBlock? block]) =>
      Navigator.push<void>(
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
      property.completeMaintenance(block);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Maintenance'),
      actions: [
        IconButton(
          tooltip: 'Add maintenance block',
          onPressed: () => _edit(context),
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: ListenableBuilder(
      listenable: property,
      builder: (context, child) {
        final blocks = property.maintenance.where(
          (block) => roomId == null || block.room == roomId,
        );
        final now = DateTime.now();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (blocks.isEmpty)
              const ListTile(
                leading: Icon(Icons.build_outlined),
                title: Text('No maintenance blocks'),
              ),
            for (final block in blocks)
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        block.reason,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${property.rooms.firstWhere((room) => room.id == block.room).name} · ${block.units} room(s)',
                      ),
                      Text('Start: ${ownerDateTime(context, block.start)}'),
                      Text(
                        'Expected completion: ${ownerDateTime(context, block.expectedEnd)}',
                      ),
                      if (block.completedAt case final completed?)
                        Text('Completed: ${ownerDateTime(context, completed)}'),
                      if (block.notes.isNotEmpty) Text(block.notes),
                      Chip(
                        label: Text(
                          block.completedAt != null
                              ? 'Completed'
                              : now.isBefore(block.start)
                              ? 'Scheduled'
                              : now.isBefore(block.expectedEnd)
                              ? 'In progress'
                              : 'Expected end passed',
                        ),
                      ),
                      if (block.completedAt == null)
                        Wrap(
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

  @override
  void dispose() {
    _units.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate() || _room == null) return;
    final saved = widget.property.saveMaintenance(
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
          DropdownButtonFormField<String>(
            initialValue: _room,
            decoration: const InputDecoration(labelText: 'Room type'),
            items: [
              for (final room in widget.property.rooms)
                DropdownMenuItem(value: room.id, child: Text(room.name)),
            ],
            onChanged: (value) => setState(() => _room = value),
          ),
          TextFormField(
            controller: _units,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Affected rooms'),
            validator: (text) => (int.tryParse((text ?? '').trim()) ?? 0) <= 0
                ? 'Enter a valid room count'
                : null,
          ),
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
          TextFormField(
            controller: _notes,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
            maxLines: 2,
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _save, child: const Text('Save Block')),
        ],
      ),
    ),
  );
}
