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
  final Future<void> Function(DemoBooking booking, DemoBookingStatus status)
  onStatusChanged;
  final VoidCallback onExplore;
  final String? initialReference;
  final Future<bool> Function(DemoBooking, int, String)? onStayReview;

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  _BookingFilter _filter = _BookingFilter.all;

  @override
  void initState() {
    super.initState();
    final reference = widget.initialReference;
    if (reference != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final booking = widget.bookings
            .where((booking) => booking.reference == reference)
            .firstOrNull;
        if (booking != null) _openDetails(booking);
      });
    }
  }

  void _openDetails(DemoBooking booking) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => _TravelerBookingDetailsPage(
          booking: booking,
          onStatusChanged: widget.onStatusChanged,
          canReview: widget.onStayReview != null,
          onPay: (context) => _pay(context, booking),
          onCancel: (context) async {
            final confirmed = await confirmBookingCancellation(
              context,
              booking,
            );
            if (context.mounted && confirmed == true) {
              await widget.onStatusChanged(
                booking,
                DemoBookingStatus.cancelled,
              );
            }
          },
          onReview: (context) => _reviewStay(context, booking),
        ),
      ),
    );
  }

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
    final saved =
        await widget.onStayReview?.call(booking, rating, comment) ?? false;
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
    if (booking.status != DemoBookingStatus.awaitingPayment) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Payment is available after the service provider approves the booking.',
          ),
        ),
      );
      return;
    }
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => _TravelerPaymentPage(booking: booking),
      ),
    );
    if (!context.mounted) return;
    if (paid == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Payment is not processed in the app. Contact the service provider to have your transfer verified.',
          ),
        ),
      );
    } else if (paid == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demo payment failed. You can retry.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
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
          _BookingPreviewCard(
            booking: booking,
            dates: dates,
            onTap: () => _openDetails(booking),
          ),
      ],
    );
  }
}

class _TravelerPaymentPage extends StatelessWidget {
  const _TravelerPaymentPage({required this.booking});

  final DemoBooking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final deadline = booking.paymentDeadline;
    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colors.primary, colors.tertiary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Colors.white,
                  size: 30,
                ),
                const SizedBox(height: 22),
                const Text(
                  'Amount due',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  'PKR ${booking.total}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  booking.service,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Payment summary',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _paymentAmountRow(
                    'Booking amount',
                    booking.unitPrice * booking.quantity,
                  ),
                  if (booking.discount > 0)
                    _paymentAmountRow('Discount', -booking.discount),
                  if (booking.additionalCharges > 0)
                    _paymentAmountRow(
                      'Additional charges',
                      booking.additionalCharges,
                    ),
                  const Divider(height: 22),
                  _paymentAmountRow('Total due', booking.total, strong: true),
                ],
              ),
            ),
          ),
          Card.outlined(
            child: ListTile(
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.lock_outline, color: colors.primary),
              ),
              title: const Text('Secure online payment'),
              subtitle: Text('Booking reference · ${booking.reference}'),
              trailing: Icon(
                Icons.verified_user_outlined,
                color: colors.primary,
              ),
            ),
          ),
          if (deadline != null &&
              booking.status == DemoBookingStatus.awaitingPayment)
            Card.outlined(
              child: ListTile(
                leading: Icon(Icons.timer_outlined, color: colors.tertiary),
                title: const Text('Payment window'),
                subtitle: _PaymentDeadline(deadline: deadline),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Easypaisa checkout is not enabled for this provider yet. Payment will become available here when the provider enables online checkout.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: null,
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Pay with Easypaisa'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _paymentAmountRow(String label, int amount, {bool strong = false}) {
  final textStyle = strong
      ? const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)
      : null;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label, style: textStyle)),
        Text(amount < 0 ? '− PKR ${-amount}' : 'PKR $amount', style: textStyle),
      ],
    ),
  );
}

class _BookingPreviewCard extends StatelessWidget {
  const _BookingPreviewCard({
    required this.booking,
    required this.dates,
    required this.onTap,
  });

  final DemoBooking booking;
  final MaterialLocalizations dates;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: booking.details == null
                    ? Container(
                        width: 72,
                        height: 72,
                        color: colors.primaryContainer,
                        child: Icon(
                          Icons.event_note_outlined,
                          color: colors.primary,
                        ),
                      )
                    : SafarPhoto(
                        booking.details!.service.image,
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.service,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking.summary(dates).split('\n').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: booking.status == DemoBookingStatus.confirmed
                                ? colors.primaryContainer
                                : colors.secondaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            child: Text(
                              booking.status.label,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          'PKR ${booking.total}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _TravelerBookingDetailsPage extends StatefulWidget {
  const _TravelerBookingDetailsPage({
    required this.booking,
    required this.onStatusChanged,
    required this.canReview,
    required this.onPay,
    required this.onCancel,
    required this.onReview,
  });

  final DemoBooking booking;
  final Future<void> Function(DemoBooking, DemoBookingStatus) onStatusChanged;
  final bool canReview;
  final Future<void> Function(BuildContext) onPay;
  final Future<void> Function(BuildContext) onCancel;
  final Future<void> Function(BuildContext) onReview;

  @override
  State<_TravelerBookingDetailsPage> createState() =>
      _TravelerBookingDetailsPageState();
}

class _TravelerBookingDetailsPageState
    extends State<_TravelerBookingDetailsPage> {
  DemoBooking get booking => widget.booking;

  Future<void> _run(Future<void> Function(BuildContext) action) async {
    await action(context);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final details = booking.details;
    return Scaffold(
      appBar: AppBar(title: const Text('Booking Details')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 230,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (details != null)
                    SafarPhoto(details.service.image, fit: BoxFit.cover)
                  else
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [colors.primary, colors.tertiary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: const Icon(
                        Icons.explore_outlined,
                        size: 82,
                        color: Colors.white70,
                      ),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xE6000000)],
                        stops: [0.32, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(alpha: .94),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        booking.status.label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          details?.service.kind == ReservationKind.car
                              ? 'CAR RENTAL BOOKING'
                              : details?.service.kind == ReservationKind.tour
                              ? 'TRAVEL PACKAGE BOOKING'
                              : 'YOUR TRIP',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          booking.service,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Booking reference · ${booking.reference}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (booking.status == DemoBookingStatus.awaitingPayment &&
              booking.paymentDeadline != null)
            Card.outlined(
              child: ListTile(
                leading: Icon(Icons.timer_outlined, color: colors.tertiary),
                title: const Text('Complete payment before the timer ends'),
                subtitle: _PaymentDeadline(deadline: booking.paymentDeadline!),
              ),
            ),
          _BookingOverview(booking: booking),
          if (details != null)
            Card.outlined(
              margin: const EdgeInsets.only(top: 4, bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      details.service.kind == ReservationKind.car
                          ? 'Renter Details'
                          : 'Traveler details',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _bookingDetailLine(
                      context,
                      Icons.person_outline,
                      details.service.kind == ReservationKind.car
                          ? 'Renter name'
                          : 'Lead traveler',
                      details.traveler,
                    ),
                    if (details.travelerPhone.isNotEmpty)
                      _bookingDetailLine(
                        context,
                        Icons.phone_outlined,
                        'Phone number',
                        details.travelerPhone,
                      ),
                    if (details.guestCount != null)
                      _bookingDetailLine(
                        context,
                        Icons.groups_outlined,
                        'Guests',
                        '${details.guestCount}',
                      ),
                    if (details.guideName.isNotEmpty)
                      _bookingDetailLine(
                        context,
                        Icons.badge_outlined,
                        'Travel guide',
                        details.guideName,
                      ),
                    if (details.requests.isNotEmpty)
                      _bookingDetailLine(
                        context,
                        Icons.chat_bubble_outline,
                        'Special requests',
                        details.requests,
                      ),
                  ],
                ),
              ),
            ),
          if (details != null)
            Card.outlined(
              child: ListTile(
                leading: Icon(Icons.policy_outlined, color: colors.primary),
                title: Text(
                  details.service.kind == ReservationKind.car
                      ? 'Rental Terms & Cancellation'
                      : details.service.kind == ReservationKind.tour
                      ? 'Package Terms & Cancellation'
                      : 'Reservation and cancellation policy',
                ),
                subtitle: Text(details.service.policy),
              ),
            ),
          if (booking.rejectionReason case final reason?)
            Card.outlined(
              child: ListTile(
                leading: Icon(Icons.info_outline, color: colors.error),
                title: const Text('Provider response'),
                subtitle: Text(reason),
              ),
            ),
          if (booking.ownerReviewResponse case final response?)
            Card.outlined(
              child: ListTile(
                leading: Icon(
                  Icons.rate_review_outlined,
                  color: colors.primary,
                ),
                title: const Text('Guest house response'),
                subtitle: Text(response),
              ),
            ),
          if (booking.extensions.isNotEmpty)
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: StayExtensionSlips(booking: booking),
              ),
            ),
          const SizedBox(height: 8),
          if (booking.status == DemoBookingStatus.awaitingPayment)
            FilledButton.icon(
              onPressed: () => _run(widget.onPay),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Proceed to Payment'),
            ),
          if (booking.canCancelAt(DateTime.now()))
            OutlinedButton.icon(
              onPressed: () => _run(widget.onCancel),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancel booking'),
            ),
          if (booking.hasDemoTicket)
            FilledButton.tonalIcon(
              onPressed: () => showBookingPass(context, booking),
              icon: const Icon(Icons.qr_code_2_outlined),
              label: const Text('Generate Booking Slip'),
            ),
          if (booking.needsOwnerApproval &&
              booking.status == DemoBookingStatus.completed &&
              booking.review == null &&
              widget.canReview)
            OutlinedButton.icon(
              onPressed: () => _run(widget.onReview),
              icon: const Icon(Icons.star_outline_rounded),
              label: const Text('Review stay'),
            ),
          if (booking.paidAt != null)
            OutlinedButton.icon(
              onPressed: () => showDemoReceipt(context, booking),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('View Receipt'),
            ),
        ],
      ),
    );
  }
}

Widget _bookingDetailLine(
  BuildContext context,
  IconData icon,
  String label,
  String value,
) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 2),
              Text(value, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    ),
  );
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
    if (booking.details?.service.kind == ReservationKind.car) {
      return _RentalBookingOverview(booking: booking);
    }
    if (booking.details?.service.kind == ReservationKind.tour) {
      return _TourBookingOverview(booking: booking);
    }
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final details = booking.details;
    String dateTime(DateTime value) =>
        '${localizations.formatMediumDate(value)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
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
              dateTime(booking.dates.start),
            ),
            if (details != null)
              (
                Icons.route_outlined,
                details.option,
                details.specifications.join('\n'),
              ),
            (Icons.event_busy_outlined, end, dateTime(booking.dates.end)),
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

class _RentalBookingOverview extends StatelessWidget {
  const _RentalBookingOverview({required this.booking});

  final DemoBooking booking;

  String _specification(String prefix, {String fallback = 'Not provided'}) {
    final details = booking.details;
    if (details == null) return fallback;
    for (final item in details.specifications) {
      if (item.startsWith('$prefix:')) {
        final value = item.substring(prefix.length + 1).trim();
        if (value.isNotEmpty) return value;
      }
    }
    return fallback;
  }

  Widget _amount(BuildContext context, String label, int value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Expanded(child: Text(label)),
      Text('${value < 0 ? '−' : ''}Rs. ${value.abs()}'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final details = booking.details!;
    String dateTime(DateTime value) =>
        '${localizations.formatMediumDate(value)} · '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
    final vehicleInfo = details.specifications.isEmpty
        ? 'Vehicle details unavailable'
        : details.specifications.first;
    final drivingNotes = details.specifications
        .where((item) => item.startsWith('Bring '))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Rental Itinerary',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                _bookingDetailLine(
                  context,
                  Icons.directions_car_filled_outlined,
                  'Vehicle',
                  booking.service,
                ),
                _bookingDetailLine(
                  context,
                  Icons.login_rounded,
                  'Pickup',
                  '${dateTime(booking.dates.start)}\n${_specification('Pickup')}',
                ),
                if (_specification('Pickup map', fallback: '').isNotEmpty)
                  _bookingDetailLine(
                    context,
                    Icons.map_outlined,
                    'Pickup map',
                    'Google Maps pin attached',
                  ),
                _bookingDetailLine(
                  context,
                  Icons.logout_rounded,
                  'Return',
                  '${dateTime(booking.dates.end)}\n${_specification('Return')}',
                ),
                if (_specification('Return map', fallback: '').isNotEmpty)
                  _bookingDetailLine(
                    context,
                    Icons.map_outlined,
                    'Return map',
                    'Google Maps pin attached',
                  ),
              ],
            ),
          ),
        ),
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Vehicle Details',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                _bookingDetailLine(
                  context,
                  Icons.confirmation_number_outlined,
                  'Booking reference',
                  booking.reference,
                ),
                _bookingDetailLine(
                  context,
                  Icons.tune_outlined,
                  'Vehicle and rental option',
                  '${details.option}\n$vehicleInfo',
                ),
                for (final note in drivingNotes)
                  _bookingDetailLine(
                    context,
                    Icons.info_outline_rounded,
                    'Important note',
                    note,
                  ),
              ],
            ),
          ),
        ),
        Card.filled(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Payment Summary / Receipt',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${booking.quantity} rental day(s) · ${booking.reference}',
                ),
                _amount(
                  context,
                  'Rental charges',
                  booking.unitPrice * booking.quantity,
                ),
                if (booking.discount > 0)
                  _amount(context, 'Promotional savings', -booking.discount),
                if (booking.additionalCharges > 0)
                  _amount(context, 'Driver service', booking.additionalCharges),
                const Divider(height: 20),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: _amount(
                      context,
                      booking.paidAt == null ? 'Booking Total' : 'Total Paid',
                      booking.total,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TourBookingOverview extends StatelessWidget {
  const _TourBookingOverview({required this.booking});

  final DemoBooking booking;

  Widget _amount(BuildContext context, String label, int value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Expanded(child: Text(label)),
      Text('${value < 0 ? '−' : ''}Rs. ${value.abs()}'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final details = booking.details!;
    String dateTime(DateTime value) =>
        '${localizations.formatMediumDate(value)} · '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
    final departureNote = details.specifications.firstOrNull ?? '';
    final itinerary = details.specifications.skip(1).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Package Itinerary',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                _bookingDetailLine(
                  context,
                  Icons.explore_outlined,
                  'Package',
                  booking.service,
                ),
                _bookingDetailLine(
                  context,
                  Icons.departure_board_outlined,
                  'Departure',
                  dateTime(booking.dates.start),
                ),
                if (departureNote.isNotEmpty)
                  _bookingDetailLine(
                    context,
                    Icons.location_on_outlined,
                    'Departure details',
                    departureNote,
                  ),
                for (final item in itinerary)
                  _bookingDetailLine(
                    context,
                    item.startsWith('Includes')
                        ? Icons.check_circle_outline
                        : Icons.route_outlined,
                    item.startsWith('Includes') ? 'Included' : 'Journey plan',
                    item,
                  ),
                _bookingDetailLine(
                  context,
                  Icons.assignment_return_outlined,
                  'Return',
                  dateTime(booking.dates.end),
                ),
                _bookingDetailLine(
                  context,
                  Icons.groups_outlined,
                  'Travelers',
                  '${details.guestCount ?? booking.quantity}',
                ),
              ],
            ),
          ),
        ),
        Card.filled(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Payment Summary / Receipt',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text('${booking.reference} · ${booking.quantity} traveler(s)'),
                _amount(
                  context,
                  'Package charges',
                  booking.unitPrice * booking.quantity,
                ),
                if (booking.discount > 0)
                  _amount(context, 'Package savings', -booking.discount),
                if (booking.additionalCharges > 0)
                  _amount(
                    context,
                    'Additional charges',
                    booking.additionalCharges,
                  ),
                const Divider(height: 20),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: _amount(
                      context,
                      booking.paidAt == null ? 'Booking Total' : 'Total Paid',
                      booking.total,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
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
    this.onPersistSave,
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
  final Future<void> Function(String)? onPersistSave;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  bool _editing = false;
  bool _saving = false;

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
            onPressed: _saving
                ? null
                : () async {
                    if (!_form.currentState!.validate()) return;
                    final name = _name.text.trim();
                    setState(() => _saving = true);
                    try {
                      await widget.onPersistSave?.call(name);
                      widget.onSave(name);
                    } catch (_) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Profile could not be saved. Check your connection and try again.',
                          ),
                        ),
                      );
                      return;
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                    if (!mounted) return;
                    FocusScope.of(context).unfocus();
                    setState(() => _editing = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          widget.onPersistSave == null
                              ? 'Profile saved for this session'
                              : 'Profile updated',
                        ),
                      ),
                    );
                  },
            child: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save Profile'),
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
            'Save an itinerary from Guide to see it here.',
          ),
        ),
        _action(Icons.event_note_outlined, 'My Bookings', widget.onBookings),
        _action(Icons.history, 'Travel History', _travelHistory),
        _action(
          Icons.help_outline,
          'Help & Support',
          () => _showItems('Help & Support', const [
            'To request a demo booking, choose a listing in Explore and select your dates.',
            'To save a trip, draft an itinerary in Guide and tap Save Itinerary.',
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
