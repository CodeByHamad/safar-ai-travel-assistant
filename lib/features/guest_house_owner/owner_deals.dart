import '../../core/platform/safar_method_channel.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import '../auth/registration_cover_uploader.dart';
import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';
import 'owner_front_desk.dart';
import 'property_deal.dart';

String _dealStatus(DemoProperty property, PropertyDeal deal, DateTime now) =>
    property.isDealEnded(deal.id)
    ? 'Ended'
    : !deal.published
    ? 'Draft'
    : !now.isBefore(deal.end)
    ? 'Expired'
    : now.isBefore(deal.start)
    ? 'Scheduled'
    : 'Active';

class OwnerDeals extends StatefulWidget {
  const OwnerDeals({
    super.key,
    required this.property,
    required this.repository,
    this.activeOnly = false,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;
  final bool activeOnly;

  @override
  State<OwnerDeals> createState() => _OwnerDealsState();
}

class _OwnerDealsState extends State<OwnerDeals> {
  String _filter = 'All';

  void _edit([PropertyDeal? deal]) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (context) =>
          _DealEditor(property: widget.property, existing: deal),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.property, widget.repository]),
    builder: (context, child) {
      final now = DateTime.now();
      final deals = widget.activeOnly
          ? widget.property.publishedDeals(now)
          : widget.property.campaigns.where(
              (deal) =>
                  _filter == 'All' ||
                  _dealStatus(widget.property, deal, now) == _filter,
            );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!widget.activeOnly) ...[
            Text(
              'Seasonal deals',
              style: Theme.of(context).textTheme.titleLarge,
            ),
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
                  'Ended',
                  'Draft',
                ])
                  ChoiceChip(
                    label: Text(filter),
                    selected: filter == _filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
              ],
            ),
          ],
          if (deals.isEmpty)
            ListTile(
              title: Text(
                widget.activeOnly
                    ? 'No active campaigns'
                    : 'No deals in this category',
              ),
            ),
          for (final deal in deals)
            Card.outlined(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openOwnerDealDetails(
                  context,
                  widget.property,
                  widget.repository,
                  deal,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SafarPhoto(deal.image, height: 120),
                    ListTile(
                      title: Text(deal.title),
                      subtitle: Text(
                        '${_dealStatus(widget.property, deal, now)} · ${deal.description}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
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
  late final _id =
      widget.existing?.id ?? 'deal-${DateTime.now().microsecondsSinceEpoch}';
  bool _picking = false;
  bool _saving = false;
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
    id: _id,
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

  Future<void> _save(bool published) async {
    if (_picking || _saving || !_form.currentState!.validate()) return;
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
    setState(() => _saving = true);
    try {
      await widget.property.saveDeal(deal);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      final message = switch (error) {
        RegistrationCoverException(:final message) => message,
        FirebaseException(code: 'permission-denied') =>
          'Firestore denied the deal save for this account.',
        _ =>
          'The deal could not be saved. Check your connection and try again.',
      };
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickBanner() async {
    if (_picking || _saving) return;
    setState(() => _picking = true);
    try {
      final source = await const SafarMethodChannel('safar/room_photos')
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
    String? suffix,
    int maxLines = 1,
  }) => TextFormField(
    controller: controller,
    keyboardType: number
        ? TextInputType.number
        : maxLines > 1
        ? TextInputType.multiline
        : TextInputType.text,
    minLines: maxLines > 1 ? 2 : 1,
    maxLines: maxLines,
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix,
      alignLabelWithHint: maxLines > 1,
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
  );

  Future<void> _pickCampaignDate(bool isStart) async {
    final next = await pickOwnerDateTime(context, isStart ? _start : _end);
    if (!mounted || next == null) return;
    setState(() {
      if (isStart) {
        _start = next;
      } else {
        _end = next;
      }
    });
  }

  Future<void> _pickStayDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: _stay,
    );
    if (mounted && range != null) setState(() => _stay = range);
  }

  void _showPreview(PropertyDeal deal) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(deal.title.isEmpty ? 'Offer Preview' : deal.title),
      content: SingleChildScrollView(
        child: Text(
          [
            if (deal.description.isNotEmpty) deal.description,
            'Minimum ${deal.minNights} night(s) and ${deal.minRooms} room(s)',
            if (deal.terms.isNotEmpty) deal.terms,
          ].join('\n\n'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final deal = _deal(false);
    final activeRooms = widget.property.activeRooms.toList();
    final room = activeRooms
        .where((room) => _rooms.isEmpty || _rooms.contains(room.id))
        .firstOrNull;
    final savings = room == null ? 0 : dealSavings(deal, room.rate, 1);
    final date = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final percentage = _kind == DealDiscount.percent;
    final existing = widget.existing;
    final isLive =
        existing != null &&
        widget.property.canEndDeal(existing, DateTime.now());
    final banners = {
      'baltit': 'Baltit Fort',
      'guest_exterior': 'Guest house',
      'guest_terrace': 'Valley terrace',
    };
    banners.putIfAbsent(_image, () => 'Selected photo');

    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'Create Deal' : 'Edit Deal'),
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                color: colors.surfaceContainerLow,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Stack(
                      children: [
                        SafarPhoto(_image, width: double.infinity, height: 176),
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Chip(
                            avatar: const Icon(Icons.visibility_outlined),
                            label: const Text('Live preview'),
                            backgroundColor: colors.surface,
                            side: BorderSide.none,
                          ),
                        ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: FilledButton.tonalIcon(
                            onPressed: _picking ? null : _pickBanner,
                            icon: _picking
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_camera_outlined),
                            label: const Text('Change photo'),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            deal.title.isEmpty
                                ? 'Your campaign title'
                                : deal.title,
                            style: theme.textTheme.titleLarge,
                          ),
                          if (deal.description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              deal.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Chip(
                                label: Text(
                                  percentage
                                      ? '${deal.value}% off'
                                      : 'PKR ${deal.value} off',
                                ),
                                backgroundColor: colors.primaryContainer,
                                side: BorderSide.none,
                              ),
                              if (room != null) ...[
                                Text(
                                  'PKR ${room.rate}',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                                Text(
                                  'PKR ${room.rate - savings} / night',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ],
                            ],
                          ),
                          if (room != null)
                            Text(room.name, style: theme.textTheme.bodySmall),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              onPressed: () => _showPreview(deal),
                              icon: const Icon(Icons.open_in_new, size: 16),
                              label: const Text('View Offer'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _DealSection(
                title: 'Campaign details',
                icon: Icons.edit_note_rounded,
                children: [
                  _field('Campaign title', _title),
                  _field('Description', _description, maxLines: 4),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_image),
                    initialValue: _image,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Banner photograph',
                      prefixIcon: Icon(Icons.image_outlined),
                    ),
                    items: [
                      for (final entry in banners.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _image = value ?? _image),
                  ),
                ],
              ),
              _DealSection(
                title: 'Discount',
                icon: Icons.percent_rounded,
                children: [
                  SegmentedButton<DealDiscount>(
                    segments: const [
                      ButtonSegment(
                        value: DealDiscount.percent,
                        label: Text('Percentage'),
                      ),
                      ButtonSegment(
                        value: DealDiscount.fixed,
                        label: Text('Fixed PKR'),
                      ),
                    ],
                    selected: {_kind},
                    showSelectedIcon: false,
                    onSelectionChanged: (value) =>
                        setState(() => _kind = value.single),
                  ),
                  _field(
                    'Discount value',
                    _value,
                    number: true,
                    max: percentage ? 100 : null,
                    suffix: percentage ? '%' : 'PKR per room-night',
                  ),
                ],
              ),
              _DealSection(
                title: 'Campaign schedule',
                icon: Icons.calendar_month_outlined,
                children: [
                  for (final (label, at, isStart) in [
                    ('Starts', _start, true),
                    ('Expires', _end, false),
                  ])
                    _DealDateControl(
                      label: label,
                      value: ownerDateTime(context, at),
                      onTap: () => _pickCampaignDate(isStart),
                    ),
                  if (!_end.isAfter(_start))
                    Text(
                      'The expiry must be after the start.',
                      style: TextStyle(color: colors.error),
                    ),
                  _DealDateControl(
                    label: 'Eligible stay dates',
                    value: _stay == null
                        ? 'Any stay dates'
                        : '${date.formatShortDate(_stay!.start)} – ${date.formatShortDate(_stay!.end)}',
                    onTap: _pickStayDates,
                  ),
                  if (_stay != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => setState(() => _stay = null),
                        child: const Text('Clear stay dates'),
                      ),
                    ),
                ],
              ),
              _DealSection(
                title: 'Booking eligibility',
                icon: Icons.meeting_room_outlined,
                children: [
                  Text('Eligible rooms', style: theme.textTheme.titleSmall),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilterChip(
                        label: const Text('All active rooms'),
                        selected: _rooms.isEmpty,
                        onSelected: (_) => setState(_rooms.clear),
                      ),
                      for (final room in activeRooms)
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
                  _field('Minimum nights', _nights, number: true),
                  _field('Minimum rooms', _units, number: true),
                  _field(
                    'Redemption limit (optional)',
                    _limit,
                    number: true,
                    optional: true,
                  ),
                ],
              ),
              _DealSection(
                title: 'Terms and conditions',
                icon: Icons.receipt_long_outlined,
                children: [
                  _field(
                    'Terms (optional)',
                    _terms,
                    optional: true,
                    maxLines: 5,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: OverflowBar(
          spacing: 10,
          overflowSpacing: 8,
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          children: [
            OutlinedButton.icon(
              onPressed: _picking || _saving ? null : () => _save(false),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save Draft'),
            ),
            FilledButton.icon(
              onPressed: _picking || _saving ? null : () => _save(true),
              icon: const Icon(Icons.check_rounded),
              label: Text(isLive ? 'Save Changes' : 'Publish Deal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DealSection extends StatelessWidget {
  const _DealSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card.outlined(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: Icon(icon, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
              for (final child in children) ...[
                const SizedBox(height: 12),
                child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DealDateControl extends StatelessWidget {
  const _DealDateControl({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(Icons.event_outlined, color: colors.primary),
        title: Text(label),
        subtitle: Text(value),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

Future<void> openOwnerDealDetails(
  BuildContext context,
  DemoProperty property,
  DemoBookingRepository repository,
  PropertyDeal deal,
) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => ListenableBuilder(
      listenable: Listenable.merge([property, repository]),
      builder: (context, child) {
        final current = property.campaigns.firstWhere(
          (entry) => entry.id == deal.id,
        );
        final now = DateTime.now();
        final colors = Theme.of(context).colorScheme;
        final date = MaterialLocalizations.of(context);
        final records = property
            .bookings(repository)
            .where((booking) => booking.details?.promotionId == current.id)
            .toList();
        final paid = records
            .where((booking) => booking.paidAt != null)
            .toList();
        final roomNames = {
          for (final room in property.rooms) room.id: room.name,
        };
        final discount = current.kind == DealDiscount.percent
            ? '${date.formatDecimal(current.value)}% off'
            : 'PKR ${date.formatDecimal(current.value)} off';
        final savings = paid.fold(0, (sum, booking) => sum + booking.discount);

        return Scaffold(
          appBar: AppBar(title: const Text('Deal Details')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _DealHero(
                deal: current,
                status: _dealStatus(property, current, now),
                discount: discount,
              ),
              _DealSection(
                title: 'Booking activity',
                icon: Icons.insights_outlined,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _DealMetric(
                          label: 'Booking requests',
                          value: date.formatDecimal(records.length),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DealMetric(
                          label: 'Paid bookings',
                          value: date.formatDecimal(paid.length),
                        ),
                      ),
                    ],
                  ),
                  _DealMetric(
                    label: 'Guest savings on paid bookings',
                    value: 'PKR ${date.formatDecimal(savings)}',
                  ),
                ],
              ),
              _DealSection(
                title: 'Campaign schedule',
                icon: Icons.calendar_month_outlined,
                children: [
                  _DealFact(
                    label: 'Starts',
                    value: ownerDateTime(context, current.start),
                    icon: Icons.event_available_outlined,
                  ),
                  _DealFact(
                    label: 'Expires',
                    value: ownerDateTime(context, current.end),
                    icon: Icons.event_busy_outlined,
                  ),
                  _DealFact(
                    label: 'Eligible stay dates',
                    value: current.stayStart == null || current.stayEnd == null
                        ? 'Any stay dates'
                        : '${date.formatMediumDate(current.stayStart!)} – ${date.formatMediumDate(current.stayEnd!)}',
                    icon: Icons.nights_stay_outlined,
                  ),
                ],
              ),
              _DealSection(
                title: 'Booking eligibility',
                icon: Icons.meeting_room_outlined,
                children: [
                  _DealFact(
                    label: 'Eligible rooms',
                    value: current.roomIds.isEmpty
                        ? 'All active rooms'
                        : current.roomIds
                              .map((id) => roomNames[id] ?? id)
                              .join(', '),
                    icon: Icons.bed_outlined,
                  ),
                  _DealFact(
                    label: 'Minimum stay',
                    value:
                        '${current.minNights} ${current.minNights == 1 ? 'night' : 'nights'} · ${current.minRooms} ${current.minRooms == 1 ? 'room' : 'rooms'}',
                    icon: Icons.checklist_rounded,
                  ),
                  _DealFact(
                    label: 'Redemption limit',
                    value: current.limit?.toString() ?? 'Unlimited',
                    icon: Icons.confirmation_number_outlined,
                  ),
                ],
              ),
              if (current.terms.isNotEmpty)
                _DealSection(
                  title: 'Terms and conditions',
                  icon: Icons.receipt_long_outlined,
                  children: [Text(current.terms)],
                ),
            ],
          ),
          bottomNavigationBar: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SafeArea(
              top: false,
              child: Material(
                color: colors.surfaceContainerLow,
                elevation: 4,
                shadowColor: colors.shadow.withValues(alpha: .22),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(SafarCorners.feature),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.spaceEvenly,
                    spacing: 8,
                    overflowSpacing: 6,
                    overflowAlignment: OverflowBarAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (context) => _DealEditor(
                              property: property,
                              existing: current,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Deal'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.error,
                        ),
                        onPressed: property.canEndDeal(current, now)
                            ? () => _confirmEndDeal(context, property, current)
                            : null,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: Text(
                          property.isDealEnded(current.id)
                              ? 'Deal Ended'
                              : 'End Deal',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  ),
);

class _DealHero extends StatelessWidget {
  const _DealHero({
    required this.deal,
    required this.status,
    required this.discount,
  });

  final PropertyDeal deal;
  final String status;
  final String discount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (statusIcon, statusColor, statusBackground) = switch (status) {
      'Active' => (
        Icons.check_circle_outline,
        colors.onPrimaryContainer,
        colors.primaryContainer,
      ),
      'Scheduled' => (
        Icons.schedule,
        colors.onTertiaryContainer,
        colors.tertiaryContainer,
      ),
      'Ended' || 'Expired' => (
        Icons.stop_circle_outlined,
        colors.onSurfaceVariant,
        colors.surfaceContainerHigh,
      ),
      _ => (Icons.edit_note, colors.onSurface, colors.surface),
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(SafarCorners.feature),
      child: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: colors.surfaceContainerHigh,
              child: SafarPhoto(deal.image),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x33000000),
                    Color(0x66000000),
                    Color(0xED000000),
                  ],
                  stops: [0, .42, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Chip(
                      avatar: Icon(statusIcon, color: statusColor, size: 17),
                      label: Text(status),
                      labelStyle: TextStyle(color: statusColor),
                      backgroundColor: statusBackground,
                      side: BorderSide.none,
                    ),
                    Chip(
                      avatar: Icon(
                        Icons.local_offer_outlined,
                        color: colors.onPrimary,
                        size: 17,
                      ),
                      label: Text(discount),
                      labelStyle: TextStyle(color: colors.onPrimary),
                      backgroundColor: colors.primary,
                      side: BorderSide.none,
                    ),
                  ],
                ),
                const SizedBox(height: 82),
                Text(
                  deal.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (deal.kind == DealDiscount.fixed)
                  const Text(
                    'Fixed discount per room per night',
                    style: TextStyle(color: Colors.white),
                  ),
                if (deal.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    deal.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DealMetric extends StatelessWidget {
  const _DealMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(SafarCorners.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: colors.onPrimaryContainer,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _DealFact extends StatelessWidget {
  const _DealFact({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: colors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelLarge),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _confirmEndDeal(
  BuildContext context,
  DemoProperty property,
  PropertyDeal deal,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('End this deal?'),
      content: Text(
        '${deal.title} will stop appearing to travelers and new bookings will no longer receive the discount. Existing bookings keep their prices.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Keep Deal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('End Deal'),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    try {
      if (await property.endDeal(deal.id) && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Deal ended.')));
      }
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Deal could not be ended. Try again.')),
        );
    }
  }
}
