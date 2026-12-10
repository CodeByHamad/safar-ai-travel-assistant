import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/safar_photo.dart';
import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';
import 'owner_front_desk.dart';
import 'property_deal.dart';

class OwnerDeals extends StatefulWidget {
  const OwnerDeals({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerDeals> createState() => _OwnerDealsState();
}

class _OwnerDealsState extends State<OwnerDeals> {
  String _filter = 'All';
  String status(PropertyDeal deal, DateTime now) => !deal.published
      ? 'Draft'
      : !now.isBefore(deal.end)
      ? 'Expired'
      : now.isBefore(deal.start)
      ? 'Scheduled'
      : 'Active';

  void _edit([PropertyDeal? deal]) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (context) =>
          _DealEditor(property: widget.property, existing: deal),
    ),
  );

  Future<void> _details(PropertyDeal deal) async {
    final records = widget.property
        .bookings(widget.repository)
        .where((booking) => booking.details?.promotionId == deal.id)
        .toList();
    final paid = records.where((booking) => booking.paidAt != null);
    final edit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(deal.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(deal.description),
              Text(
                '${ownerDateTime(context, deal.start)} – ${ownerDateTime(context, deal.end)}',
              ),
              Text(
                'Minimum ${deal.minNights} night(s) and ${deal.minRooms} room(s)',
              ),
              if (deal.terms.isNotEmpty) Text(deal.terms),
              const SizedBox(height: 12),
              Text('${records.length} requests · ${paid.length} paid'),
              Text(
                'Guest savings on paid bookings: PKR ${paid.fold(0, (sum, booking) => sum + booking.discount)}',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Edit Deal'),
          ),
        ],
      ),
    );
    if (mounted && edit == true) _edit(deal);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.property, widget.repository]),
    builder: (context, child) {
      final now = DateTime.now();
      final deals = widget.property.campaigns.where(
        (deal) => _filter == 'All' || status(deal, now) == _filter,
      );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Seasonal deals', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('Create Deal'),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final filter in [
                'All',
                'Active',
                'Scheduled',
                'Expired',
                'Draft',
              ])
                ChoiceChip(
                  label: Text(filter),
                  selected: filter == _filter,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
            ],
          ),
          if (deals.isEmpty)
            const ListTile(title: Text('No deals in this category')),
          for (final deal in deals)
            Card.outlined(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SafarPhoto(deal.image, height: 120),
                  ListTile(
                    title: Text(deal.title),
                    subtitle: Text(
                      '${status(deal, now)} · ${deal.description}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _details(deal),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      '${widget.property.bookings(widget.repository).where((booking) => booking.details?.promotionId == deal.id).length} requests using this deal',
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _DealEditor extends StatefulWidget {
  const _DealEditor({required this.property, this.existing});
  final DemoProperty property;
  final PropertyDeal? existing;

  @override
  State<_DealEditor> createState() => _DealEditorState();
}

class _DealEditorState extends State<_DealEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _description = TextEditingController(
    text: widget.existing?.description,
  );
  late final _terms = TextEditingController(text: widget.existing?.terms);
  late final _value = TextEditingController(
    text: (widget.existing?.value ?? 20).toString(),
  );
  late final _nights = TextEditingController(
    text: (widget.existing?.minNights ?? 1).toString(),
  );
  late final _units = TextEditingController(
    text: (widget.existing?.minRooms ?? 1).toString(),
  );
  late final _limit = TextEditingController(
    text: widget.existing?.limit?.toString(),
  );
  late final _rooms = {...?widget.existing?.roomIds};
  late var _kind = widget.existing?.kind ?? DealDiscount.percent;
  late var _image = widget.existing?.image ?? 'baltit';
  bool _picking = false;
  late var _start = widget.existing?.start ?? DateTime.now();
  late var _end = widget.existing?.end ?? _start.add(const Duration(days: 7));
  late DateTimeRange? _stay = widget.existing?.stayStart == null
      ? null
      : DateTimeRange(
          start: widget.existing!.stayStart!,
          end: widget.existing!.stayEnd!,
        );

  @override
  void dispose() {
    for (final field in [
      _title,
      _description,
      _terms,
      _value,
      _nights,
      _units,
      _limit,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  PropertyDeal _deal(bool published) => (
    id: widget.existing?.id ?? 'deal-${DateTime.now().microsecondsSinceEpoch}',
    title: _title.text.trim(),
    description: _description.text.trim(),
    terms: _terms.text.trim(),
    image: _image,
    roomIds: Set.unmodifiable(_rooms),
    kind: _kind,
    value: int.tryParse(_value.text.trim()) ?? 0,
    start: _start,
    end: _end,
    minNights: int.tryParse(_nights.text.trim()) ?? 1,
    minRooms: int.tryParse(_units.text.trim()) ?? 1,
    limit: int.tryParse(_limit.text.trim()),
    stayStart: _stay?.start,
    stayEnd: _stay?.end,
    published: published,
  );

  void _save(bool published) {
    if (_picking || !_form.currentState!.validate()) return;
    final deal = _deal(published);
    final eligible = widget.property.activeRooms.where(
      (room) => _rooms.isEmpty || _rooms.contains(room.id),
    );
    if (!_end.isAfter(_start) ||
        (published && !_end.isAfter(DateTime.now())) ||
        eligible.isEmpty ||
        (_kind == DealDiscount.fixed &&
            eligible.any((room) => deal.value > room.rate))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Check the campaign dates, eligible rooms, and discount against the nightly price.',
          ),
        ),
      );
      return;
    }
    widget.property.saveDeal(deal);
    Navigator.pop(context);
  }

  Future<void> _pickBanner() async {
    setState(() => _picking = true);
    try {
      final source = await const MethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && source != null) setState(() => _image = source);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to choose a banner.')),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo selection is available on Android.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool number = false,
    bool optional = false,
    int? max,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) => setState(() {}),
      validator: (value) {
        final input = (value ?? '').trim();
        if (optional && input.isEmpty) return null;
        if (!number) return input.isEmpty ? 'Required' : null;
        final parsed = int.tryParse(input);
        return parsed == null || parsed < 1 || (max != null && parsed > max)
            ? 'Enter a valid amount'
            : null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final deal = _deal(false);
    final room = widget.property.activeRooms
        .where((room) => _rooms.isEmpty || _rooms.contains(room.id))
        .firstOrNull;
    final savings = room == null ? 0 : dealSavings(deal, room.rate, 1);
    final date = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Create Deal' : 'Edit Deal'),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field('Campaign title', _title),
              _field('Description', _description),
              DropdownButtonFormField<String>(
                key: ValueKey(_image),
                initialValue: _image,
                decoration: const InputDecoration(
                  labelText: 'Banner photograph',
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'baltit',
                    child: Text('Baltit Fort'),
                  ),
                  const DropdownMenuItem(
                    value: 'guest_exterior',
                    child: Text('Guest house'),
                  ),
                  const DropdownMenuItem(
                    value: 'guest_terrace',
                    child: Text('Valley terrace'),
                  ),
                  if (_image.startsWith('/'))
                    DropdownMenuItem(
                      value: _image,
                      child: const Text('Selected photo'),
                    ),
                ],
                onChanged: (value) => setState(() => _image = value ?? _image),
              ),
              OutlinedButton.icon(
                onPressed: _picking ? null : _pickBanner,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choose Banner Photo'),
              ),
              const SizedBox(height: 10),
              const Text('Eligible rooms · leave empty for all active rooms'),
              Wrap(
                spacing: 6,
                children: [
                  for (final room in widget.property.activeRooms)
                    FilterChip(
                      label: Text(room.name),
                      selected: _rooms.contains(room.id),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _rooms.add(room.id);
                        } else {
                          _rooms.remove(room.id);
                        }
                      }),
                    ),
                ],
              ),
              DropdownButtonFormField<DealDiscount>(
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Discount type'),
                items: const [
                  DropdownMenuItem(
                    value: DealDiscount.percent,
                    child: Text('Percentage'),
                  ),
                  DropdownMenuItem(
                    value: DealDiscount.fixed,
                    child: Text('Fixed PKR per room-night'),
                  ),
                ],
                onChanged: (value) => setState(() => _kind = value ?? _kind),
              ),
              const SizedBox(height: 10),
              _field(
                'Discount value',
                _value,
                number: true,
                max: _kind == DealDiscount.percent ? 100 : null,
              ),
              for (final (label, at, isStart) in [
                ('Starts', _start, true),
                ('Expires', _end, false),
              ])
                OutlinedButton(
                  onPressed: () async {
                    final next = await pickOwnerDateTime(context, at);
                    if (!mounted || next == null) return;
                    setState(() {
                      if (isStart) {
                        _start = next;
                      } else {
                        _end = next;
                      }
                    });
                  },
                  child: Text('$label: ${ownerDateTime(context, at)}'),
                ),
              OutlinedButton(
                onPressed: () async {
                  final now = DateTime.now();
                  final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 2, 12, 31),
                    initialDateRange: _stay,
                  );
                  if (mounted && range != null) setState(() => _stay = range);
                },
                child: Text(
                  _stay == null
                      ? 'Choose eligible stay dates (optional)'
                      : '${date.formatShortDate(_stay!.start)} – ${date.formatShortDate(_stay!.end)}',
                ),
              ),
              if (_stay != null)
                TextButton(
                  onPressed: () => setState(() => _stay = null),
                  child: const Text('Clear stay dates'),
                ),
              _field('Minimum nights', _nights, number: true),
              _field('Minimum rooms', _units, number: true),
              _field(
                'Redemption limit (optional)',
                _limit,
                number: true,
                optional: true,
              ),
              _field('Terms (optional)', _terms, optional: true),
              Card.outlined(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SafarPhoto(_image, height: 110),
                    ListTile(
                      title: Text(
                        deal.title.isEmpty ? 'Offer preview' : deal.title,
                      ),
                      subtitle: Text(
                        '${room?.name ?? 'No eligible room'}'
                        '\n${date.formatMediumDate(_start)} – ${date.formatMediumDate(_end)}',
                      ),
                      trailing: Chip(
                        label: Text(
                          _kind == DealDiscount.percent
                              ? '${deal.value}% off'
                              : 'PKR ${deal.value} off',
                        ),
                      ),
                    ),
                    if (room != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Wrap(
                          spacing: 10,
                          children: [
                            Text(
                              'PKR ${room.rate}',
                              style: const TextStyle(
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            Text(
                              'PKR ${room.rate - savings} · Save PKR $savings',
                            ),
                          ],
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text(
                              deal.title.isEmpty ? 'Offer Preview' : deal.title,
                            ),
                            content: Text(
                              [
                                if (deal.description.isNotEmpty)
                                  deal.description,
                                'Minimum ${deal.minNights} night(s) and ${deal.minRooms} room(s)',
                                if (deal.terms.isNotEmpty) deal.terms,
                              ].join('\n\n'),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        ),
                        child: const Text('View Offer'),
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => _save(false),
                    child: const Text('Save Draft'),
                  ),
                  FilledButton(
                    onPressed: () => _save(true),
                    child: const Text('Publish Deal'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
