import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';

typedef DailyBusiness = ({
  DateTime date,
  int revenue,
  int bookings,
  int occupied,
  int capacity,
});

typedef BusinessBreakdown = ({int bookings, int revenue, int savings});

class OwnerBusinessStats {
  OwnerBusinessStats(
    DemoProperty property,
    DemoBookingRepository repository,
    this.range,
    this.now,
  ) {
    final records = property
        .bookings(repository)
        .where((booking) => booking.remote)
        .toList();
    bool isVerifiedPayment(DemoBooking booking) =>
        booking.remote &&
        booking.paidAt != null &&
        (booking.source == DemoBookingSource.walkIn ||
            booking.paymentVerifiedBy != null);
    final cohort = records
        .where((booking) => includes(booking.requestedAt))
        .toList();
    reservations = cohort.length;
    walkIns = cohort
        .where((booking) => booking.source == DemoBookingSource.walkIn)
        .length;
    cancellations = cohort
        .where((booking) => booking.status == DemoBookingStatus.cancelled)
        .length;
    pending = _sum(
      cohort.where(
        (booking) =>
            booking.status == DemoBookingStatus.pending ||
            booking.status == DemoBookingStatus.awaitingPayment,
      ),
    );
    confirmed = _sum(
      cohort.where(
        (booking) =>
            booking.status == DemoBookingStatus.confirmed ||
            booking.status == DemoBookingStatus.ongoing ||
            booking.status == DemoBookingStatus.completed,
      ),
    );
    completed = _sum(
      records.where(
        (booking) =>
            includes(booking.checkedOutAt) && isVerifiedPayment(booking),
      ),
      value: (booking) => booking.total,
    );
    averageValue = cohort.isEmpty ? 0 : _sum(cohort) / cohort.length;
    averageNights = cohort.isEmpty
        ? 0
        : cohort.fold(
                0,
                (sum, booking) =>
                    sum +
                    DateTime.utc(
                          booking.dates.end.year,
                          booking.dates.end.month,
                          booking.dates.end.day,
                        )
                        .difference(
                          DateTime.utc(
                            booking.dates.start.year,
                            booking.dates.start.month,
                            booking.dates.start.day,
                          ),
                        )
                        .inDays,
              ) /
              cohort.length;

    int received(DemoBooking booking, bool Function(DateTime?) inPeriod) =>
        isVerifiedPayment(booking) && inPeriod(booking.paidAt)
        ? booking.total
        : 0;
    revenue = _sum(records, value: (booking) => received(booking, includes));

    for (final booking in records) {
      final count = includes(booking.requestedAt) ? 1 : 0;
      final amount = received(booking, includes);
      if (count == 0 && amount == 0) continue;
      final listing = property.roomFor(booking);
      final room = listing?.category == null
          ? listing?.name ?? booking.details!.option
          : '${listing!.category!.label} Room';
      final entry = rooms[room];
      rooms[room] = (
        bookings: (entry?.bookings ?? 0) + count,
        revenue: (entry?.revenue ?? 0) + amount,
        savings: 0,
      );
      final id = booking.details!.promotionId;
      if (id != null) {
        final title =
            property.campaigns
                .where((deal) => deal.id == id)
                .firstOrNull
                ?.title ??
            booking.details!.promotionTitle ??
            'Campaign';
        final entry = campaigns[id]?.value;
        campaigns[id] = MapEntry(title, (
          bookings: (entry?.bookings ?? 0) + count,
          revenue: (entry?.revenue ?? 0) + amount,
          savings: (entry?.savings ?? 0) + (count == 1 ? booking.discount : 0),
        ));
      }
    }

    for (
      var day = DateUtils.dateOnly(range.start);
      !day.isAfter(range.end);
      day = DateUtils.addDaysToDate(day, 1)
    ) {
      final occupied = records
          .where((booking) {
            final arrival = booking.checkedInAt;
            final departure = booking.checkedOutAt;
            return arrival != null &&
                !DateUtils.dateOnly(arrival).isAfter(day) &&
                (departure == null
                    ? booking.status == DemoBookingStatus.ongoing
                    : DateUtils.dateOnly(departure).isAfter(day));
          })
          .fold(0, (sum, booking) => sum + booking.details!.inventoryUnits);
      final capacity = property.activeRooms.fold(
        0,
        (sum, room) =>
            sum +
            room.units -
            property.inventory(room, records, day, now).maintenance,
      );
      daily.add((
        date: day,
        occupied: occupied,
        capacity: capacity,
        revenue: _sum(
          records,
          value: (booking) =>
              received(booking, (date) => DateUtils.isSameDay(day, date)),
        ),
        bookings: cohort
            .where((booking) => DateUtils.isSameDay(day, booking.requestedAt))
            .length,
      ));
    }
  }

  final DateTimeRange range;
  final DateTime now;
  late final int revenue,
      completed,
      pending,
      confirmed,
      reservations,
      walkIns,
      cancellations;
  late final double averageValue, averageNights;
  final daily = <DailyBusiness>[];
  final rooms = <String, BusinessBreakdown>{};
  final campaigns = <String, MapEntry<String, BusinessBreakdown>>{};

  int get online => reservations - walkIns;
  double get cancellationRate =>
      reservations == 0 ? 0 : cancellations / reservations;
  double get occupancy {
    final supply = daily.fold(0, (sum, day) => sum + day.capacity);
    return supply == 0
        ? 0
        : (daily.fold(0, (sum, day) => sum + day.occupied) / supply).clamp(
            0,
            1,
          );
  }

  bool includes(DateTime? date) =>
      date != null &&
      !DateUtils.dateOnly(date).isBefore(DateUtils.dateOnly(range.start)) &&
      !DateUtils.dateOnly(date).isAfter(DateUtils.dateOnly(range.end));

  int _sum(
    Iterable<DemoBooking> bookings, {
    int Function(DemoBooking)? value,
  }) => bookings.fold(
    0,
    (sum, booking) => sum + (value?.call(booking) ?? booking.total),
  );
}
