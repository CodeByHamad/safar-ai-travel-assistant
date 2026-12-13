import 'package:flutter/material.dart';

import '../../core/widgets/safar_photo.dart';
import '../bookings/booking_model.dart';
import '../bookings/booking_pass.dart';
import '../bookings/stay_booking_actions.dart';

export '../bookings/booking_model.dart';

class TripPlannerTab extends StatefulWidget {
  const TripPlannerTab({super.key, required this.plans, required this.onSave});

  final List<String> plans;
  final ValueChanged<String> onSave;

  @override
  State<TripPlannerTab> createState() => _TripPlannerTabState();
}

class _TripPlannerTabState extends State<TripPlannerTab> {
  static const _itineraries = {
    'Hunza': 'Day 1: Karimabad and Baltit Fort\nDay 2: Attabad Lake\nDay 3: Passu Cones',
    'Skardu': 'Day 1: Kharpocho Fort\nDay 2: Upper Kachura Lake\nDay 3: Katpana Desert',
    'Islamabad':
        'Day 1: Faisal Mosque\nDay 2: Lok Virsa Museum\nDay 3: Margalla Hills',
  };

  String _destination = 'Hunza';
  String? _draft;

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Demo planner using preset three-day itineraries.'),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _destination,
          decoration: const InputDecoration(labelText: 'Destination'),
          items: [
            for (final destination in _itineraries.keys)
              DropdownMenuItem(value: destination, child: Text(destination)),
          ],
          onChanged: (value) => setState(() {
            _destination = value ?? _destination;
            _draft = null;
          }),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => setState(() {
            _draft = '$_destination\n${_itineraries[_destination]}';
          }),
          child: const Text('Draft Itinerary'),
        ),
        if (draft != null) ...[
          _ItineraryCard(draft),
          OutlinedButton(
            onPressed: () {
              widget.onSave(draft);
              setState(() => _draft = null);
            },
            child: const Text('Save Itinerary'),
          ),
        ],
        if (widget.plans.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Saved itineraries',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final plan in widget.plans) _ItineraryCard(plan),
        ],
      ],
    );
  }
}

class _ItineraryCard extends StatelessWidget {
  const _ItineraryCard(this.plan);

  final String plan;

  @override
  Widget build(BuildContext context) {
    return Card.outlined(
      child: Padding(padding: const EdgeInsets.all(16), child: Text(plan)),
    );
  }
}

enum _BookingFilter { all, confirmed, pending, cancelled }

class BookingsTab extends StatefulWidget {
  const BookingsTab({
    super.key,
    required this.bookings,
    required this.onStatusChanged,
    required this.onExplore,
    this.initialReference,
    this.onStayReview,
  });

  final List<DemoBooking> bookings;
  final void Function(DemoBooking booking, DemoBookingStatus status)
  onStatusChanged;
  final VoidCallback onExplore;
  final String? initialReference;
  final bool Function(DemoBooking, int, String)? onStayReview;

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  _BookingFilter _filter = _BookingFilter.all;
  late String? _selectedBooking = widget.initialReference;

  Future<void> _reviewStay(BuildContext context, DemoBooking booking) async {
    var rating = 0;
    var comment = '';
    final submit = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, change) => AlertDialog(
          scrollable: true,
          title: const Text('Review your stay'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                children: [
                  for (var star = 1; star <= 5; star++)
                    IconButton(
                      tooltip: 'Rate $star out of 5',
                      icon: Icon(
                        star <= rating ? Icons.star : Icons.star_border,
                      ),
                      onPressed: () => change(() => rating = star),
                    ),
                ],
              ),
              TextField(
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'What was your stay like?',
                ),
                onChanged: (value) => comment = value,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: rating == 0
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Submit Review'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || submit != true) return;
    final saved = widget.onStayReview?.call(booking, rating, comment) ?? false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'Review saved for this completed stay.'
              : 'This booking is no longer eligible.',
        ),
      ),
    );
  }

  Future<void> _pay(BuildContext context, DemoBooking booking) async {
    final paid = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Demo payment'),
        content: Text(
          '${booking.service}\n\n'
          '${booking.quantity} × PKR ${booking.unitPrice} per ${booking.unit}\n'
          '${booking.discount > 0 ? 'Discount: PKR ${booking.discount}\n' : ''}'
          '${booking.additionalCharges > 0 ? 'Additional charges: PKR ${booking.additionalCharges}\n' : ''}'
          'Total: PKR ${booking.total}\n\n'
          'This simulation uses no card details and makes no charge.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Simulate Failure'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Simulate Payment'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (paid == true) {
      widget.onStatusChanged(booking, DemoBookingStatus.confirmed);
      if (booking.status == DemoBookingStatus.confirmed) {
        showDemoReceipt(context, booking);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The payment window has closed.')),
        );
      }
    } else if (paid == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demo payment failed. You can retry.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final visible = widget.bookings.where(
      (booking) => switch (_filter) {
        _BookingFilter.all => true,
        _BookingFilter.confirmed =>
          booking.status == DemoBookingStatus.confirmed,
        _BookingFilter.pending =>
          booking.status == DemoBookingStatus.pending ||
              booking.status == DemoBookingStatus.awaitingPayment,
        _BookingFilter.cancelled =>
          booking.status == DemoBookingStatus.cancelled ||
              booking.status == DemoBookingStatus.rejected ||
              booking.status == DemoBookingStatus.expired,
      },
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.bookings.isEmpty) const Text('Demo booking requests'),
        if (widget.bookings.isEmpty) ...[
          const SizedBox(height: 12),
          const Text('You have no booking requests yet.'),
          OutlinedButton(
            onPressed: widget.onExplore,
            child: const Text('Explore Services'),
          ),
        ],
        if (widget.bookings.isNotEmpty) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (filter, label) in const [
                  (_BookingFilter.confirmed, 'Confirmed'),
                  (_BookingFilter.pending, 'Pending'),
                  (_BookingFilter.all, 'All'),
                  (_BookingFilter.cancelled, 'Closed'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        filter == _BookingFilter.confirmed
                            ? 'Confirmed (${widget.bookings.where((b) => b.status == DemoBookingStatus.confirmed).length})'
                            : filter == _BookingFilter.pending
                            ? 'Pending (${widget.bookings.where((b) => b.status == DemoBookingStatus.pending || b.status == DemoBookingStatus.awaitingPayment).length})'
                            : label,
                      ),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ],
            ),
          ),
          if (visible.isEmpty) const Text('No bookings in this category.'),
        ],
        for (final booking in visible)
          Card.outlined(
            child: Column(
              children: [
                ListTile(
                  leading: booking.details == null
                      ? const Icon(Icons.event_note_outlined)
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SafarPhoto(
                            booking.details!.service.image,
                            width: 58,
                            height: 52,
                            fit: BoxFit.cover,
                          ),
                        ),
                  title: Text(booking.service),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(booking.summary(dates).split('\n').first),
                      const SizedBox(height: 4),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: booking.status == DemoBookingStatus.confirmed
                              ? colors.primaryContainer
                              : colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Text(booking.status.label),
                        ),
                      ),
                    ],
                  ),
                  trailing: Icon(
                    _selectedBooking == booking.reference
                        ? Icons.expand_less
                        : Icons.chevron_right,
                  ),
                  onTap: () => setState(() {
                    _selectedBooking = _selectedBooking == booking.reference
                        ? null
                        : booking.reference;
                  }),
                ),
                if (_selectedBooking == booking.reference ||
                    (_selectedBooking == null &&
                        booking.status == DemoBookingStatus.confirmed &&
                        identical(
                          booking,
                          visible
                              .where(
                                (b) => b.status == DemoBookingStatus.confirmed,
                              )
                              .first,
                        )))
                  _BookingOverview(booking: booking),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Text(
                    '${booking.status == DemoBookingStatus.confirmed ? 'Total paid' : 'Booking total'} · PKR ${booking.total}',
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: colors.primary),
                  ),
                ),
                if (booking.status == DemoBookingStatus.awaitingPayment &&
                    booking.paymentDeadline != null)
                  _PaymentDeadline(deadline: booking.paymentDeadline!),
                if (booking.rejectionReason case final reason?)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('Rejection reason: $reason'),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (booking.status == DemoBookingStatus.pending &&
                        !booking.needsOwnerApproval)
                      TextButton(
                        onPressed: () => widget.onStatusChanged(
                          booking,
                          DemoBookingStatus.awaitingPayment,
                        ),
                        child: const Text('Simulate Approval'),
                      ),
                    if (booking.status == DemoBookingStatus.awaitingPayment)
                      FilledButton(
                        onPressed: () => _pay(context, booking),
                        child: const Text('Pay Now'),
                      ),
                    if (booking.canCancelAt(DateTime.now()))
                      TextButton(
                        onPressed: () async {
                          final confirmed = await confirmBookingCancellation(
                            context,
                            booking,
                          );
                          if (context.mounted && confirmed == true) {
                            widget.onStatusChanged(
                              booking,
                              DemoBookingStatus.cancelled,
                            );
                          }
                        },
                        child: const Text('Cancel booking'),
                      ),
                    if (booking.hasDemoTicket)
                      FilledButton.tonal(
                        onPressed: () => showBookingPass(context, booking),
                        child: const Text('Booking Pass'),
                      ),
                    if (booking.needsOwnerApproval &&
                        booking.status == DemoBookingStatus.completed &&
                        booking.review == null &&
                        widget.onStayReview != null)
                      OutlinedButton(
                        onPressed: () => _reviewStay(context, booking),
                        child: const Text('Review stay'),
                      ),
                    if (booking.paidAt != null)
                      TextButton(
                        onPressed: () => showDemoReceipt(context, booking),
                        child: const Text('View Receipt'),
                      ),
                  ],
                ),
                StayExtensionSlips(booking: booking),
                if (booking.ownerReviewResponse case final response?)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Guest house response'),
                    subtitle: Text(response),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PaymentDeadline extends StatefulWidget {
  const _PaymentDeadline({required this.deadline});
  final DateTime deadline;

  @override
  State<_PaymentDeadline> createState() => _PaymentDeadlineState();
}

class _PaymentDeadlineState extends State<_PaymentDeadline> {
  final _ticks = Stream<int>.periodic(
    const Duration(seconds: 1),
    (tick) => tick,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    stream: _ticks,
    builder: (context, snapshot) {
      final seconds = widget.deadline.difference(DateTime.now()).inSeconds + 1;
      final remaining = seconds < 0 ? 0 : seconds;
      final minutes = (remaining ~/ 60).toString().padLeft(2, '0');
      final remainder = (remaining % 60).toString().padLeft(2, '0');
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Text(
          'Payment window · $minutes:$remainder remaining',
          style: Theme.of(context).textTheme.labelLarge,
        ),
      );
    },
  );
}

class _BookingOverview extends StatelessWidget {
  const _BookingOverview({required this.booking});

  final DemoBooking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final details = booking.details;
    final (start, end) = switch (details?.service.kind) {
      ReservationKind.stay => ('Check in', 'Check out'),
      ReservationKind.car => ('Pick up vehicle', 'Return vehicle'),
      ReservationKind.tour => ('Tour departure', 'Tour return'),
      null => ('Reservation starts', 'Reservation ends'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Trip Itinerary', style: theme.textTheme.titleMedium),
          for (final (icon, title, subtitle) in [
            (
              Icons.event_available_outlined,
              start,
              localizations.formatMediumDate(booking.dates.start),
            ),
            if (details != null)
              (
                Icons.route_outlined,
                details.option,
                details.specifications.join('\n'),
              ),
            (
              Icons.event_busy_outlined,
              end,
              localizations.formatMediumDate(booking.dates.end),
            ),
          ])
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  VerticalDivider(
                    width: 16,
                    thickness: 2,
                    color: theme.colorScheme.primary,
                  ),
                  Expanded(
                    child: ListTile(
                      dense: true,
                      leading: Icon(icon, color: theme.colorScheme.primary),
                      title: Text(title),
                      subtitle: Text(subtitle),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Card.filled(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Trip Summary / Receipt',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${booking.reference} · ${booking.quantity} ${booking.unit}(s)',
                  ),
                  _amount(
                    'Original amount',
                    booking.unitPrice * booking.quantity,
                  ),
                  if (booking.discount > 0)
                    _amount('Promotional savings', -booking.discount),
                  if (booking.additionalCharges > 0)
                    _amount('Additional charges', booking.additionalCharges),
                  const Divider(),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: _amount(
                        booking.status == DemoBookingStatus.confirmed
                            ? 'Total Paid'
                            : 'Booking Total',
                        booking.total,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _amount(String label, int value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Expanded(child: Text(label)),
      Text('${value < 0 ? '−' : ''}Rs. ${value.abs()}'),
    ],
  );
}

void showDemoReceipt(BuildContext context, DemoBooking booking) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Demo receipt'),
      content: Text(
        '${booking.reference}\n${booking.service}\n'
        '${booking.summary(MaterialLocalizations.of(context), original: true)}\n\n'
        'Simulated amount paid: PKR ${booking.total}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

class ProfileTab extends StatefulWidget {
  const ProfileTab({
    super.key,
    required this.name,
    required this.favorites,
    required this.plans,
    required this.bookings,
    required this.appearance,
    required this.onAppearanceChanged,
    required this.onBookings,
    required this.onSignOut,
    required this.onSwitchToOwner,
    required this.onSave,
  });

  final String name;
  final List<String> favorites;
  final List<String> plans;
  final List<DemoBooking> bookings;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;
  final VoidCallback onBookings;
  final VoidCallback onSignOut;
  final VoidCallback onSwitchToOwner;
  final ValueChanged<String> onSave;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  bool _editing = false;

  void _travelHistory() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Travel History')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Saved Trips',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (widget.plans.isEmpty)
                const ListTile(title: Text('No saved trips yet.')),
              for (final plan in widget.plans) _ItineraryCard(plan),
              const SizedBox(height: 20),
              Text('Bookings', style: Theme.of(context).textTheme.titleLarge),
              if (widget.bookings.isEmpty)
                const ListTile(title: Text('No booking requests yet.')),
              for (final booking in widget.bookings)
                Card.outlined(
                  child: ListTile(
                    leading: const Icon(Icons.event_note_outlined),
                    title: Text(booking.service),
                    subtitle: Text(
                      booking.summary(MaterialLocalizations.of(context)),
                    ),
                    onTap: booking.status == DemoBookingStatus.confirmed
                        ? () => showDemoReceipt(context, booking)
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _settings() async {
    final mode = await showDialog<ThemeMode>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Settings'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Appearance'),
          ),
          for (final (mode, label) in const [
            (ThemeMode.system, 'Use device setting'),
            (ThemeMode.light, 'Light'),
            (ThemeMode.dark, 'Dark'),
          ])
            ListTile(
              title: Text(label),
              selected: widget.appearance == mode,
              trailing: widget.appearance == mode
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(context, mode),
            ),
        ],
      ),
    );
    if (mounted && mode != null) widget.onAppearanceChanged(mode);
  }

  void _showItems(String title, List<String> items, String emptyMessage) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: 0.6,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (items.isEmpty) ListTile(title: Text(emptyMessage)),
              for (final item in items) ListTile(title: Text(item)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'This clears your demo profile, favorites, saved trips, and booking requests for this session.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) widget.onSignOut();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Icon(Icons.account_circle_outlined, size: 64),
        Text(
          widget.name.isEmpty ? 'Traveler' : widget.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        if (_editing) ...[
          Form(
            key: _form,
            child: TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Display name'),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Enter your name' : null,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              widget.onSave(_name.text.trim());
              FocusScope.of(context).unfocus();
              setState(() => _editing = false);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Profile saved for this session')),
              );
            },
            child: const Text('Save Profile'),
          ),
        ] else
          OutlinedButton.icon(
            onPressed: () => setState(() => _editing = true),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Profile'),
          ),
        const SizedBox(height: 12),
        _action(Icons.settings_outlined, 'Settings', _settings),
        _action(
          Icons.swap_horiz,
          'Guest House Owner (demo)',
          widget.onSwitchToOwner,
        ),
        _action(
          Icons.favorite_border,
          'Favorites',
          () => _showItems(
            'Favorites',
            widget.favorites,
            'Favorite a listing to see it here.',
          ),
        ),
        _action(
          Icons.route_outlined,
          'Saved Trips',
          () => _showItems(
            'Saved Trips',
            widget.plans,
            'Save an itinerary from AI Planner to see it here.',
          ),
        ),
        _action(Icons.event_note_outlined, 'My Bookings', widget.onBookings),
        _action(Icons.history, 'Travel History', _travelHistory),
        _action(
          Icons.help_outline,
          'Help & Support',
          () => _showItems('Help & Support', const [
            'To request a demo booking, choose a listing in Explore and select your dates.',
            'To save a trip, draft an itinerary in AI Planner and tap Save Itinerary.',
          ], ''),
        ),
        _action(
          Icons.info_outline,
          'About Safar AI',
          () => showAboutDialog(
            context: context,
            applicationName: 'Safar AI',
            children: const [
              Text('A travel planning and booking prototype for Pakistan.'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Sign Out'),
        ),
      ],
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) {
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
