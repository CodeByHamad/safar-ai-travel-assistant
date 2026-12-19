import '../../core/platform/safar_method_channel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import 'travel_agency_models.dart';
import 'travel_agency_repository.dart';

String _dealMoney(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);

String _dealDate(DateTime value) =>
    '${value.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][value.month - 1]} ${value.year}';

String _dealStatusLabel(AgencyDeal deal, DateTime now) =>
    switch (deal.statusAt(now)) {
      AgencyDealStatus.draft => 'Draft',
      AgencyDealStatus.scheduled => 'Scheduled',
      AgencyDealStatus.active => 'Active',
      AgencyDealStatus.expired => 'Expired',
      AgencyDealStatus.ended => 'Ended',
    };

class AgencyDealsScreen extends StatefulWidget {
  const AgencyDealsScreen({super.key, required this.repository});
  final TravelAgencyRepository repository;

  @override
  State<AgencyDealsScreen> createState() => _AgencyDealsScreenState();
}

class _AgencyDealsScreenState extends State<AgencyDealsScreen> {
  AgencyDealStatus? _filter;

  void _edit([AgencyDeal? deal]) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) =>
          _AgencyDealEditor(repository: widget.repository, existing: deal),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) {
      final now = DateTime.now();
      final deals = widget.repository.deals.where(
        (deal) => _filter == null || deal.statusAt(now) == _filter,
      );
      final colors = Theme.of(context).colorScheme;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(SafarCorners.feature),
              gradient: LinearGradient(
                colors: [colors.primary, colors.primary.withValues(alpha: .78)],
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.local_offer_outlined,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Travel deals',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Publish offers for selected trips, set dates and track redemptions.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: .9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create deal'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              for (final status in AgencyDealStatus.values)
                ChoiceChip(
                  label: Text(_dealStatusName(status)),
                  selected: _filter == status,
                  onSelected: (_) => setState(() => _filter = status),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (deals.isEmpty)
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.local_offer_outlined,
                      size: 36,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _filter == null
                          ? 'No deals yet'
                          : 'No ${_dealStatusName(_filter!).toLowerCase()} deals',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Create a deal to offer a clear saving on your travel packages.',
                    ),
                  ],
                ),
              ),
            )
          else
            for (final deal in deals)
              _AgencyDealCard(
                repository: widget.repository,
                deal: deal,
                onTap: () => _openDetails(deal),
              ),
        ],
      );
    },
  );

  void _openDetails(AgencyDeal deal) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) =>
          AgencyDealDetails(repository: widget.repository, dealId: deal.id),
    ),
  );
}

String _dealStatusName(AgencyDealStatus status) => switch (status) {
  AgencyDealStatus.draft => 'Draft',
  AgencyDealStatus.scheduled => 'Scheduled',
  AgencyDealStatus.active => 'Active',
  AgencyDealStatus.expired => 'Expired',
  AgencyDealStatus.ended => 'Ended',
};

class _AgencyDealCard extends StatelessWidget {
  const _AgencyDealCard({
    required this.repository,
    required this.deal,
    required this.onTap,
  });
  final TravelAgencyRepository repository;
  final AgencyDeal deal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = deal.statusAt(DateTime.now());
    final packageText = deal.packageIds.isEmpty
        ? 'All published packages'
        : deal.packageIds
              .map((id) => repository.package(id)?.title)
              .whereType<String>()
              .join(' · ');
    final discount = deal.discountType == AgencyDealDiscount.percent
        ? '${deal.discountValue}% off'
        : 'Rs ${_dealMoney(deal.discountValue)} off / traveler';
    final statusColor = switch (status) {
      AgencyDealStatus.active => const Color(0xFF1E7A52),
      AgencyDealStatus.scheduled => const Color(0xFF4C5E85),
      AgencyDealStatus.expired || AgencyDealStatus.ended => colors.error,
      AgencyDealStatus.draft => colors.onSurfaceVariant,
    };
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 142,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SafarPhoto(deal.image),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x12000000), Color(0xB0092D2E)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: _dealPill(
                      context,
                      _dealStatusLabel(deal, DateTime.now()),
                      statusColor,
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: _dealPill(context, discount, colors.primary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    deal.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    deal.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.map_outlined, size: 16, color: colors.primary),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          packageText.isEmpty
                              ? 'Selected packages'
                              : packageText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${repository.dealRedemptions(deal.id)} used',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_dealDate(deal.start)} – ${_dealDate(deal.end)}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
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

Widget _dealPill(BuildContext context, String text, Color accent) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(
    color: Theme.of(context).colorScheme.surface.withValues(alpha: .95),
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
    text,
    style: Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: accent, fontWeight: FontWeight.w800),
  ),
);

class AgencyDealDetails extends StatelessWidget {
  const AgencyDealDetails({
    super.key,
    required this.repository,
    required this.dealId,
  });
  final TravelAgencyRepository repository;
  final String dealId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final deal = repository.deal(dealId);
      if (deal == null) {
        return const Scaffold(body: Center(child: Text('Deal not found.')));
      }
      final colors = Theme.of(context).colorScheme;
      final used = repository.dealRedemptions(deal.id);
      final savingsTotal = repository.bookings
          .where(
            (booking) =>
                booking.dealId == deal.id &&
                booking.status != AgencyBookingStatus.cancelled,
          )
          .fold<int>(0, (sum, booking) => sum + booking.discountAmount);
      final discounted = deal.discountType == AgencyDealDiscount.percent
          ? '${deal.discountValue}% off'
          : 'Rs ${_dealMoney(deal.discountValue)} off per traveler';
      final packageNames = deal.packageIds.isEmpty
          ? 'All published packages'
          : deal.packageIds
                .map((id) => repository.package(id)?.title ?? 'Removed package')
                .join(', ');
      final status = deal.statusAt(DateTime.now());
      return Scaffold(
        appBar: AppBar(title: const Text('Deal details')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(SafarCorners.feature),
              child: SizedBox(
                height: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SafarPhoto(deal.image),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x08000000), Color(0xC0092D2E)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _dealPill(
                            context,
                            _dealStatusLabel(deal, DateTime.now()),
                            colors.primary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            deal.title,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          Text(
                            discounted,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Offer summary',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(deal.description),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _dealMetric(
                            context,
                            'Redemptions',
                            '$used${deal.redemptionLimit == null ? '' : ' / ${deal.redemptionLimit}'}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _dealMetric(
                            context,
                            'Minimum group',
                            '${deal.minimumTravelers} travelers',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _dealMetric(
                      context,
                      'Total customer savings',
                      'Rs ${_dealMoney(savingsTotal)}',
                    ),
                  ],
                ),
              ),
            ),
            _dealFactsCard(context, 'Schedule', Icons.calendar_month_outlined, [
              ('Starts', _dealDate(deal.start)),
              ('Expires', _dealDate(deal.end)),
              ('Status', _dealStatusLabel(deal, DateTime.now())),
            ]),
            _dealFactsCard(
              context,
              'Booking eligibility',
              Icons.luggage_outlined,
              [
                ('Eligible packages', packageNames),
                ('Discount', discounted),
                (
                  'Redemption limit',
                  deal.redemptionLimit?.toString() ?? 'Unlimited',
                ),
              ],
            ),
            if (deal.images.isNotEmpty)
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.photo_library_outlined,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Supporting images',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final width = (constraints.maxWidth - 8) / 2;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final image in deal.images)
                                SizedBox(
                                  width: width,
                                  child: AspectRatio(
                                    aspectRatio: 1.15,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        SafarCorners.control,
                                      ),
                                      child: SafarPhoto(image),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            if (deal.terms.trim().isNotEmpty)
              _dealFactsCard(
                context,
                'Terms and conditions',
                Icons.receipt_long_outlined,
                [('Terms', deal.terms)],
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => _AgencyDealEditor(
                        repository: repository,
                        existing: deal,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit deal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: status == AgencyDealStatus.active
                      ? () => _confirmEnd(context, repository, deal.id)
                      : null,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: Text(
                    status == AgencyDealStatus.ended
                        ? 'Deal ended'
                        : 'End deal',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _dealMetric(BuildContext context, String label, String value) =>
    Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(SafarCorners.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );

Widget _dealFactsCard(
  BuildContext context,
  String title,
  IconData icon,
  List<(String, String)> facts,
) => Card.outlined(
  child: Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 10),
        for (final (label, value) in facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 132,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(child: Text(value)),
              ],
            ),
          ),
      ],
    ),
  ),
);

class _AgencyDealEditor extends StatefulWidget {
  const _AgencyDealEditor({required this.repository, this.existing});
  final TravelAgencyRepository repository;
  final AgencyDeal? existing;

  @override
  State<_AgencyDealEditor> createState() => _AgencyDealEditorState();
}

class _AgencyDealEditorState extends State<_AgencyDealEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _description = TextEditingController(
    text: widget.existing?.description,
  );
  late final _discount = TextEditingController(
    text: '${widget.existing?.discountValue ?? 10}',
  );
  late final _minimumTravelers = TextEditingController(
    text: '${widget.existing?.minimumTravelers ?? 1}',
  );
  late final _redemptionLimit = TextEditingController(
    text: widget.existing?.redemptionLimit?.toString(),
  );
  late final _terms = TextEditingController(text: widget.existing?.terms);
  late AgencyDealDiscount _discountType =
      widget.existing?.discountType ?? AgencyDealDiscount.percent;
  late DateTime _start =
      widget.existing?.start ?? DateUtils.dateOnly(DateTime.now());
  late DateTime _end =
      widget.existing?.end ??
      DateUtils.dateOnly(DateTime.now().add(const Duration(days: 30)));
  late String _image = widget.existing?.image ?? 'intro_agency';
  late final List<String> _images = [...?widget.existing?.images]
      .take(4)
      .toList();
  late final Set<String> _packageIds = {...?widget.existing?.packageIds};
  bool _picking = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _discount.dispose();
    _minimumTravelers.dispose();
    _redemptionLimit.dispose();
    _terms.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const imageOptions = {
      'intro_agency': 'Northern travel landscape',
      'intro_traveler': 'Mountain journey',
      'intro_plan': 'Travel experience',
      'hunza': 'Hunza Valley',
    };
    final packages = widget.repository.packages
        .where(
          (package) =>
              package.status == AgencyPackageStatus.published &&
              !DateUtils.dateOnly(package.end)
                  .isBefore(DateUtils.dateOnly(DateTime.now())),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Create deal' : 'Edit deal'),
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(SafarCorners.feature),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colors.primary,
                    colors.primary.withValues(alpha: .78),
                  ],
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.campaign_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.existing == null
                              ? 'Create a travel promotion'
                              : 'Update your promotion',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Choose eligible trips, set a clear saving, and publish it for travelers.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: .9),
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 174,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SafarPhoto(_image),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x10000000), Color(0xA0092D2E)],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          top: 12,
                          child: _dealPill(
                            context,
                            'Offer preview',
                            colors.primary,
                          ),
                        ),
                        Positioned(
                          right: 10,
                          top: 10,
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
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 12,
                          child: Text(
                            _title.text.isEmpty
                                ? 'Your travel deal'
                                : _title.text,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: DropdownButtonFormField<String>(
                      initialValue: _image,
                      decoration: const InputDecoration(
                        labelText: 'Deal banner image',
                        prefixIcon: Icon(Icons.image_outlined),
                      ),
                      items: [
                        for (final entry in imageOptions.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                        if (!imageOptions.containsKey(_image))
                          DropdownMenuItem(
                            value: _image,
                            child: Text('Current uploaded banner'),
                          ),
                      ],
                      onChanged: (value) => setState(() {
                        if (value != null) _image = value;
                      }),
                    ),
                  ),
                ],
              ),
            ),
            _editorSection(
              context,
              'Supporting images',
              Icons.photo_library_outlined,
              [
                Text(
                  'Add up to four extra photos to show more details about this offer.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 11),
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    for (var index = 0; index < _images.length; index++)
                      SizedBox(
                        width: 104,
                        height: 94,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              SafarPhoto(_images[index]),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x00000000),
                                      Color(0x65000000),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 7,
                                bottom: 6,
                                child: Text(
                                  'Photo ${index + 1}',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                              Positioned(
                                right: 4,
                                top: 4,
                                child: Material(
                                  color: colors.surface.withValues(alpha: .94),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () =>
                                        setState(() => _images.removeAt(index)),
                                    child: const Padding(
                                      padding: EdgeInsets.all(5),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_images.length < 4)
                      SizedBox(
                        width: 104,
                        height: 94,
                        child: OutlinedButton(
                          onPressed: _picking ? null : _pickSupportingImage,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(8),
                            backgroundColor: colors.surfaceContainerLow,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_picking)
                                const SizedBox.square(
                                  dimension: 21,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  color: colors.primary,
                                ),
                              const SizedBox(height: 5),
                              Text(
                                'Add photo',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${_images.length} of 4 supporting photos selected',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            _editorSection(context, 'Deal details', Icons.edit_note_outlined, [
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a deal title'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Deal title',
                  prefixIcon: Icon(Icons.local_offer_outlined),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _description,
                minLines: 2,
                maxLines: 4,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Describe the offer'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  alignLabelWithHint: true,
                ),
              ),
            ]),
            _editorSection(context, 'Discount', Icons.percent_rounded, [
              SegmentedButton<AgencyDealDiscount>(
                segments: const [
                  ButtonSegment(
                    value: AgencyDealDiscount.percent,
                    label: Text('Percentage'),
                  ),
                  ButtonSegment(
                    value: AgencyDealDiscount.fixed,
                    label: Text('Fixed / traveler'),
                  ),
                ],
                selected: {_discountType},
                showSelectedIcon: false,
                onSelectionChanged: (value) =>
                    setState(() => _discountType = value.single),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _discount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (value) {
                  final number = int.tryParse(value ?? '') ?? 0;
                  if (number < 1) return 'Enter a discount value';
                  if (_discountType == AgencyDealDiscount.percent &&
                      number > 100)
                    return 'Percentage cannot exceed 100';
                  return null;
                },
                decoration: InputDecoration(
                  labelText: 'Discount value',
                  prefixText: _discountType == AgencyDealDiscount.fixed
                      ? 'Rs '
                      : null,
                  suffixText: _discountType == AgencyDealDiscount.percent
                      ? '%'
                      : ' per traveler',
                ),
              ),
            ]),
            _editorSection(
              context,
              'Deal dates',
              Icons.calendar_month_outlined,
              [
                Row(
                  children: [
                    Expanded(
                      child: _dateButton(
                        context,
                        'Starts',
                        _start,
                        () => _pickDate(true),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _dateButton(
                        context,
                        'Expires',
                        _end,
                        () => _pickDate(false),
                      ),
                    ),
                  ],
                ),
                if (!_end.isAfter(_start))
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(
                      'Expiry must be after the start date.',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
              ],
            ),
            _editorSection(
              context,
              'Booking eligibility',
              Icons.luggage_outlined,
              [
                Text(
                  'Packages included',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    FilterChip(
                      label: const Text('All published packages'),
                      selected: _packageIds.isEmpty,
                      onSelected: (_) => setState(_packageIds.clear),
                    ),
                    for (final package in packages)
                      FilterChip(
                        label: Text(package.title),
                        selected: _packageIds.contains(package.id),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _packageIds.add(package.id);
                          } else {
                            _packageIds.remove(package.id);
                          }
                        }),
                      ),
                  ],
                ),
                TextFormField(
                  controller: _minimumTravelers,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) => (int.tryParse(value ?? '') ?? 0) < 1
                      ? 'Minimum must be at least one traveler'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Minimum travelers per booking',
                  ),
                ),
                TextFormField(
                  controller: _redemptionLimit,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) =>
                      value != null &&
                          value.isNotEmpty &&
                          (int.tryParse(value) ?? 0) < 1
                      ? 'Enter a valid redemption limit'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Redemption limit (optional)',
                    helperText: 'Leave empty for unlimited redemptions.',
                  ),
                ),
              ],
            ),
            _editorSection(
              context,
              'Terms and conditions',
              Icons.receipt_long_outlined,
              [
                TextFormField(
                  controller: _terms,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Terms (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          overflowSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _picking || _saving ? null : () => _save(false),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save draft'),
            ),
            FilledButton.icon(
              onPressed: _picking || _saving ? null : () => _save(true),
              icon: const Icon(Icons.publish_outlined),
              label: Text(
                widget.existing == null ? 'Publish deal' : 'Save changes',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editorSection(
    BuildContext context,
    String title,
    IconData icon,
    List<Widget> children,
  ) => Card.outlined(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  Widget _dateButton(
    BuildContext context,
    String label,
    DateTime date,
    VoidCallback onTap,
  ) => OutlinedButton.icon(
    onPressed: onTap,
    icon: const Icon(Icons.event_outlined),
    label: Text('$label\n${_dealDate(date)}', textAlign: TextAlign.start),
  );

  Future<void> _pickDate(bool start) async {
    final current = start ? _start : _end;
    final value = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (start) {
        _start = DateUtils.dateOnly(value);
      } else {
        _end = DateUtils.dateOnly(value);
      }
    });
  }

  Future<void> _pickBanner() async {
    setState(() => _picking = true);
    try {
      final source = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && source != null) setState(() => _image = source);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to choose a deal banner.')),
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

  Future<void> _pickSupportingImage() async {
    if (_images.length >= 4 || _picking) return;
    setState(() => _picking = true);
    try {
      final source = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && source != null && !_images.contains(source)) {
        setState(() => _images.add(source));
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to choose this photo.')),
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

  bool _saving = false;
  Future<void> _save(bool publish) async {
    if (_saving) return;
    if (_picking || !_form.currentState!.validate()) return;
    final today = DateUtils.dateOnly(DateTime.now());
    final remainingPackages = widget.repository.packages.where(
      (package) =>
          package.status == AgencyPackageStatus.published &&
          !DateUtils.dateOnly(package.end).isBefore(today) &&
          (_packageIds.isEmpty || _packageIds.contains(package.id)),
    );
    final limit = int.tryParse(_redemptionLimit.text.trim());
    if (!_end.isAfter(_start) ||
        (publish && DateUtils.dateOnly(_end).isBefore(today)) ||
        (publish && remainingPackages.isEmpty) ||
        (widget.existing != null &&
            limit != null &&
            limit < widget.repository.dealRedemptions(widget.existing!.id))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Check the deal dates, eligible packages, and redemption limit.',
          ),
        ),
      );
      return;
    }
    final item = AgencyDeal(
      id:
          widget.existing?.id ??
          'deal-${DateTime.now().microsecondsSinceEpoch}',
      title: _title.text.trim(),
      description: _description.text.trim(),
      image: _image,
      packageIds: {..._packageIds},
      discountType: _discountType,
      discountValue: int.parse(_discount.text),
      start: _start,
      end: _end,
      minimumTravelers: int.parse(_minimumTravelers.text),
      redemptionLimit: _redemptionLimit.text.trim().isEmpty ? null : limit,
      terms: _terms.text.trim(),
      images: List.unmodifiable(_images),
      published: publish,
    )..ended = widget.existing?.ended ?? false;
    setState(() => _saving = true);
    try {
      await widget.repository.saveDeal(item);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

Future<void> _confirmEnd(
  BuildContext context,
  TravelAgencyRepository repository,
  String dealId,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('End this deal?'),
      content: const Text(
        'Travelers will no longer be able to use this offer for new bookings.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep deal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('End deal'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    try {
      await repository.endDeal(dealId);
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}
