import 'dart:async';

import 'package:flutter/material.dart';

enum DemoBookingStatus {
  pending('Pending Approval'),
  awaitingPayment('Awaiting payment'),
  confirmed('Confirmed'),
  ongoing('In house'),
  completed('Completed'),
  rejected('Rejected'),
  expired('Expired'),
  cancelled('Cancelled');

  const DemoBookingStatus(this.label);
  final String label;
}

enum DemoBookingSource {
  online('Online'),
  walkIn('Walk-in');

  const DemoBookingSource(this.label);
  final String label;
}

enum WalkInPayment {
  cash('Cash payment'),
  online('Online payment');

  const WalkInPayment(this.label);
  final String label;
}

enum DemoTicketStatus {
  valid,
  unknown,
  wrongProperty,
  used,
  unpaid,
  inactive,
  outsideStay,
}

typedef StayExtension = ({
  String reference,
  DateTimeRange dates,
  int nights,
  int rooms,
  int nightlyRate,
});

class DemoBooking {
  DemoBooking({
    required this.service,
    required DateTimeRange dates,
    required this.unitPrice,
    required this.quantity,
    required this.unit,
    required this.reference,
    this.details,
    this.discount = 0,
    this.additionalCharges = 0,
    this.ownerSample = false,
    this.source = DemoBookingSource.online,
    this.walkInPayment,
    this.guestPhone,
    this.paymentReference,
    this.assignedRoomNumbers = const [],
    DemoBookingStatus initialStatus = DemoBookingStatus.pending,
    this.paidAt,
    this.checkedInAt,
    this.checkedOutAt,
    this.paymentDeadline,
    DateTime? requestedAt,
  }) : originalDates = dates,
       _status = initialStatus,
       requestedAt = requestedAt ?? DateTime.now();

  final String service;
  final DateTimeRange originalDates;
  final List<StayExtension> _extensions = [];
  List<StayExtension> get extensions => List.unmodifiable(_extensions);
  DateTimeRange get dates => _extensions.isEmpty
      ? originalDates
      : DateTimeRange(
          start: originalDates.start,
          end: _extensions.last.dates.end,
        );

  DateTimeRange extensionDates(int nights) {
    final end = dates.end;
    final newEnd = end.copyWith(day: end.day + nights);
    return DateTimeRange(start: end, end: newEnd);
  }

  final int unitPrice;
  final int quantity;
  final String unit;
  final String reference;
  final ReservationDraft? details;
  final int discount;
  final int additionalCharges;
  final bool ownerSample;
  final DemoBookingSource source;
  final WalkInPayment? walkInPayment;
  final String? guestPhone;
  final String? paymentReference;
  final List<String> assignedRoomNumbers;
  DateTime? paidAt;
  DateTime? checkedInAt;
  DateTime? checkedOutAt;
  String? checkedInBy;
  String? checkedOutBy;
  int checkoutCharges = 0;
  ({int stars, String comment, DateTime at})? review;
  String? ownerReviewResponse;
  bool reviewReported = false;
  final DateTime requestedAt;
  DemoBookingStatus _status;
  DateTime? paymentDeadline;
  DateTime? _acceptedAt;
  DateTime? _rejectedAt;
  DateTime? _cancelledAt;
  String? _rejectionReason;
  String? acceptedBy;
  String? rejectedBy;

  DemoBookingStatus get status => _status;
  DateTime? get acceptedAt => _acceptedAt;
  DateTime? get rejectedAt => _rejectedAt;
  DateTime? get cancelledAt => _cancelledAt;
  String? get rejectionReason => _rejectionReason;
  bool get needsOwnerApproval => details?.service.kind == ReservationKind.stay;
  bool canCancelAt(DateTime now) =>
      status == DemoBookingStatus.pending ||
      status == DemoBookingStatus.awaitingPayment ||
      (status == DemoBookingStatus.confirmed &&
          needsOwnerApproval &&
          checkedInAt == null &&
          now.isBefore(dates.start));
  bool get hasDemoTicket =>
      needsOwnerApproval &&
      paidAt != null &&
      (status == DemoBookingStatus.confirmed ||
          status == DemoBookingStatus.ongoing ||
          status == DemoBookingStatus.completed);
  String get ticketPayload => 'SAFAR-DEMO:$reference';
  bool get closed => switch (_status) {
    DemoBookingStatus.completed ||
    DemoBookingStatus.rejected ||
    DemoBookingStatus.expired ||
    DemoBookingStatus.cancelled => true,
    _ => false,
  };
  int get total => unitPrice * quantity - discount + additionalCharges;

  void advance(DemoBookingStatus next, {DateTime? at, String? reason}) {
    final now = at ?? DateTime.now();
    if (_status == DemoBookingStatus.awaitingPayment &&
        paymentDeadline != null &&
        !now.isBefore(paymentDeadline!)) {
      _status = DemoBookingStatus.expired;
      return;
    }
    final valid = switch (_status) {
      DemoBookingStatus.pending =>
        next == DemoBookingStatus.awaitingPayment ||
            (next == DemoBookingStatus.rejected &&
                (reason ?? '').trim().isNotEmpty) ||
            next == DemoBookingStatus.cancelled,
      DemoBookingStatus.awaitingPayment =>
        next == DemoBookingStatus.confirmed ||
            next == DemoBookingStatus.cancelled,
      DemoBookingStatus.confirmed =>
        next == DemoBookingStatus.cancelled && canCancelAt(now),
      _ => false,
    };
    if (valid) {
      _status = next;
      if (next == DemoBookingStatus.confirmed) paidAt = now;
      if (next == DemoBookingStatus.awaitingPayment) _acceptedAt = now;
      if (next == DemoBookingStatus.cancelled) _cancelledAt = now;
      if (next == DemoBookingStatus.rejected) {
        _rejectedAt = now;
        _rejectionReason = reason!.trim();
      }
    }
  }

  String summary(MaterialLocalizations formatting, {bool original = false}) {
    String dateLabel(DateTime date) {
      final day = formatting.formatShortDate(date);
      if (details == null) return day;
      final time = formatting.formatTimeOfDay(TimeOfDay.fromDateTime(date));
      return '$day · $time';
    }

    final period = original ? originalDates : dates;
    return '${dateLabel(period.start)} - ${dateLabel(period.end)}\n${status.label}';
  }
}

enum ReservationKind { stay, car, tour }

typedef BookingService = ({
  ReservationKind kind,
  String name,
  String provider,
  String location,
  String image,
  int rate,
  int promotionPercent,
  String policy,
});

class ReservationDraft {
  const ReservationDraft({
    required this.service,
    required this.dates,
    required this.option,
    required this.traveler,
    this.guideName = '',
    this.propertyId,
    this.roomTypeId,
    this.guestCount,
    this.promotionId,
    this.promotionTitle,
    this.discountSnapshot,
    required this.specifications,
    required this.requests,
    required this.inventoryUnits,
    required this.rate,
    required this.quantity,
    required this.unit,
    this.additionalCharges = 0,
  });

  final BookingService service;
  final DateTimeRange dates;
  final String option;
  final String traveler;
  final String guideName;
  final String? propertyId;
  final String? roomTypeId;
  final int? guestCount;
  final String? promotionId, promotionTitle;
  final int? discountSnapshot;
  final List<String> specifications;
  final String requests;
  final int inventoryUnits;
  final int rate;
  final int quantity;
  final String unit;
  final int additionalCharges;

  int get base => rate * quantity;
  int get discount =>
      discountSnapshot ?? base * service.promotionPercent ~/ 100;
  int get total => base - discount + additionalCharges;
}

class DemoBookingRepository extends ChangeNotifier {
  DemoBookingRepository({
    Iterable<DemoBooking> ownerSamples = const [],
    this.paymentWindow = const Duration(minutes: 30),
  }) : _records = [...ownerSamples] {
    refreshExpired();
  }

  final List<DemoBooking> _records;
  final Duration paymentWindow;
  int _sequence = 0;
  Timer? _expiryTimer;

  List<DemoBooking> get records =>
      List.unmodifiable(_records.where((booking) => !booking.ownerSample));

  Iterable<DemoBooking> forStay(String propertyName, {String? propertyId}) =>
      _records.where(
        (booking) =>
            booking.details?.service.kind == ReservationKind.stay &&
            (booking.details?.propertyId == null
                ? booking.service == propertyName
                : booking.details!.propertyId == propertyId),
      );

  void updateStatus(DemoBooking booking, DemoBookingStatus status) {
    if (!_records.contains(booking)) return;
    if (booking.needsOwnerApproval &&
        (status == DemoBookingStatus.awaitingPayment ||
            status == DemoBookingStatus.rejected)) {
      return;
    }
    final previous = booking.status;
    booking.advance(status);
    if (booking.status != previous) {
      _scheduleExpiry();
      notifyListeners();
    }
  }

  StayExtension? extendStay(
    DemoBooking booking, {
    required int nights,
    required DateTime expectedCheckout,
    required bool Function(DateTimeRange) hasAvailability,
    DateTime? at,
  }) {
    final rooms = booking.details?.inventoryUnits ?? 0;
    if (!_records.contains(booking) ||
        !booking.needsOwnerApproval ||
        booking.status != DemoBookingStatus.ongoing ||
        booking.checkedInAt == null ||
        booking.dates.end != expectedCheckout ||
        rooms < 1 ||
        nights < 1 ||
        nights > 365) {
      return null;
    }
    final dates = booking.extensionDates(nights);
    if (!dates.end.isAfter(at ?? DateTime.now()) || !hasAvailability(dates)) {
      return null;
    }
    final slip = (
      reference: '${booking.reference}-EXT-${booking._extensions.length + 1}',
      dates: dates,
      nights: nights,
      rooms: rooms,
      nightlyRate: booking.unitPrice,
    );
    booking._extensions.add(slip);
    notifyListeners();
    return slip;
  }

  bool acceptStay(
    DemoBooking booking, {
    required bool Function() hasAvailability,
    String actor = 'demo-owner',
  }) {
    refreshExpired();
    if (!_records.contains(booking) ||
        !booking.needsOwnerApproval ||
        booking.status != DemoBookingStatus.pending ||
        !hasAvailability()) {
      return false;
    }
    final now = DateTime.now();
    booking.advance(DemoBookingStatus.awaitingPayment, at: now);
    booking.acceptedBy = actor;
    booking.paymentDeadline = now.add(paymentWindow);
    _scheduleExpiry();
    notifyListeners();
    return true;
  }

  bool rejectStay(
    DemoBooking booking,
    String reason, {
    String actor = 'demo-owner',
  }) {
    if (!_records.contains(booking) ||
        !booking.needsOwnerApproval ||
        booking.status != DemoBookingStatus.pending ||
        reason.trim().isEmpty) {
      return false;
    }
    booking.advance(DemoBookingStatus.rejected, reason: reason);
    booking.rejectedBy = actor;
    notifyListeners();
    return true;
  }

  DemoBooking? findTicket(String value) {
    final input = value.trim().toUpperCase();
    return _records
        .where(
          (booking) =>
              booking.reference.toUpperCase() == input ||
              booking.ticketPayload.toUpperCase() == input,
        )
        .firstOrNull;
  }

  DemoTicketStatus verifyTicket(
    DemoBooking? booking, {
    required bool Function(DemoBooking) belongsToProperty,
    DateTime? at,
  }) {
    if (booking == null || !_records.contains(booking)) {
      return DemoTicketStatus.unknown;
    }
    if (!belongsToProperty(booking)) return DemoTicketStatus.wrongProperty;
    if (booking.checkedInAt != null ||
        booking.status == DemoBookingStatus.completed) {
      return DemoTicketStatus.used;
    }
    if (booking.closed) return DemoTicketStatus.inactive;
    if (!booking.hasDemoTicket ||
        booking.status != DemoBookingStatus.confirmed) {
      return DemoTicketStatus.unpaid;
    }
    final now = at ?? DateTime.now();
    if (DateUtils.dateOnly(now)
            .isBefore(DateUtils.dateOnly(booking.dates.start)) ||
        !booking.dates.end.isAfter(now)) {
      return DemoTicketStatus.outsideStay;
    }
    return DemoTicketStatus.valid;
  }

  bool checkIn(
    DemoBooking booking, {
    required bool Function(DemoBooking) belongsToProperty,
    required bool Function() hasCapacity,
    String actor = 'demo-owner',
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    if (verifyTicket(booking, belongsToProperty: belongsToProperty, at: now) !=
            DemoTicketStatus.valid ||
        !hasCapacity()) {
      return false;
    }
    booking.checkedInAt = now;
    booking.checkedInBy = actor;
    booking._status = DemoBookingStatus.ongoing;
    notifyListeners();
    return true;
  }

  bool checkOut(
    DemoBooking booking, {
    required bool Function(DemoBooking) belongsToProperty,
    int charges = 0,
    String actor = 'demo-owner',
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    if (!_records.contains(booking) ||
        !belongsToProperty(booking) ||
        booking.status != DemoBookingStatus.ongoing ||
        booking.checkedInAt == null ||
        now.isBefore(booking.checkedInAt!) ||
        charges < 0) {
      return false;
    }
    booking.checkedOutAt = now;
    booking.checkedOutBy = actor;
    booking.checkoutCharges = charges;
    booking._status = DemoBookingStatus.completed;
    notifyListeners();
    return true;
  }

  DemoBooking? registerWalkIn(
    ReservationDraft draft, {
    required String phone,
    required WalkInPayment payment,
    required bool paymentReceived,
    required List<String> roomNumbers,
    String? paymentReference,
  }) {
    final transferReference = paymentReference?.trim() ?? '';
    final assigned = roomNumbers
        .map((number) => number.trim().toUpperCase())
        .toSet();
    if (!paymentReceived ||
        assigned.contains('') ||
        assigned.length != roomNumbers.length ||
        assigned.length != draft.inventoryUnits ||
        assigned.isEmpty ||
        (payment == WalkInPayment.online && transferReference.isEmpty)) {
      return null;
    }
    final now = DateTime.now();
    final booking = DemoBooking(
      service: draft.service.name,
      dates: draft.dates,
      unitPrice: draft.rate,
      quantity: draft.quantity,
      unit: draft.unit,
      reference: 'GH-WALK-${now.microsecondsSinceEpoch}-${++_sequence}',
      discount: draft.discount,
      details: draft,
      ownerSample: true,
      source: DemoBookingSource.walkIn,
      guestPhone: phone,
      walkInPayment: payment,
      assignedRoomNumbers: List.unmodifiable(assigned),
      paymentReference: payment == WalkInPayment.online
          ? transferReference
          : null,
      initialStatus: DemoBookingStatus.confirmed,
      paidAt: now,
    );
    _records.insert(0, booking);
    notifyListeners();
    return booking;
  }

  bool submitStayReview(DemoBooking booking, int stars, String comment) {
    if (!_records.contains(booking) ||
        booking.ownerSample ||
        !booking.needsOwnerApproval ||
        booking.status != DemoBookingStatus.completed ||
        booking.review != null ||
        stars < 1 ||
        stars > 5) {
      return false;
    }
    booking.review = (
      stars: stars,
      comment: comment.trim(),
      at: DateTime.now(),
    );
    notifyListeners();
    return true;
  }

  bool respondToStayReview(DemoBooking booking, String response) {
    final text = response.trim();
    if (!_records.contains(booking) || booking.review == null || text.isEmpty) {
      return false;
    }
    booking.ownerReviewResponse = text;
    notifyListeners();
    return true;
  }

  bool reportStayReview(DemoBooking booking) {
    if (!_records.contains(booking) ||
        booking.review == null ||
        booking.reviewReported) {
      return false;
    }
    booking.reviewReported = true;
    notifyListeners();
    return true;
  }

  void refreshExpired({DateTime? at}) {
    final now = at ?? DateTime.now();
    var changed = false;
    for (final booking in _records) {
      final deadline = booking.paymentDeadline;
      if (booking.status != DemoBookingStatus.awaitingPayment ||
          deadline == null ||
          now.isBefore(deadline)) {
        continue;
      }
      booking.advance(DemoBookingStatus.expired, at: now);
      changed = true;
    }
    _scheduleExpiry();
    if (changed) notifyListeners();
  }

  void _scheduleExpiry() {
    _expiryTimer?.cancel();
    final deadlines =
        _records
            .where(
              (booking) => booking.status == DemoBookingStatus.awaitingPayment,
            )
            .map((booking) => booking.paymentDeadline)
            .nonNulls
            .toList()
          ..sort();
    if (deadlines.isEmpty) return;
    _expiryTimer = Timer(
      deadlines.first.difference(DateTime.now()),
      refreshExpired,
    );
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  Iterable<DemoBooking> activeFor(
    BookingService service,
    DateTimeRange dates,
  ) => _records.where((booking) {
    return booking.service == service.name &&
        !booking.closed &&
        booking.dates.start.isBefore(dates.end) &&
        dates.start.isBefore(booking.dates.end);
  });

  DemoBooking submit(ReservationDraft draft) {
    final booking = DemoBooking(
      service: draft.service.name,
      dates: draft.dates,
      unitPrice: draft.rate,
      quantity: draft.quantity,
      unit: draft.unit,
      reference: 'DEMO-${DateTime.now().microsecondsSinceEpoch}-${++_sequence}',
      discount: draft.discount,
      additionalCharges: draft.additionalCharges,
      details: draft,
    );
    _records.insert(0, booking);
    notifyListeners();
    return booking;
  }
}
