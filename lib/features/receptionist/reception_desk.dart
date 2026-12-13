import 'package:flutter/foundation.dart';

import '../bookings/booking_model.dart';
import '../guest_house_owner/owner_demo_data.dart';
import '../guest_house_owner/owner_operations.dart';

/// Property-scoped access to the shared demo repositories.
class ReceptionDesk {
  ReceptionDesk(this._property, this._repository, this.staffId)
    : changes = Listenable.merge([_property, _repository]);

  final DemoProperty _property;
  final DemoBookingRepository _repository;
  final String staffId;
  final Listenable changes;

  ReceptionAccess get access => _property.receptionAccess(staffId);

  bool can(ReceptionPermission permission) =>
      _property.receptionistCan(staffId, permission);

  bool canView(DemoBooking booking) =>
      can(ReceptionPermission.bookings) &&
      _property.ownsBooking(booking) &&
      _property.bookings(_repository).contains(booking);

  int availableFor(DemoBooking booking) {
    if (!canView(booking) || !can(ReceptionPermission.availability)) return 0;
    final room = _property.roomFor(booking);
    return room == null
        ? 0
        : _property.availableForStay(
            room,
            bookings,
            booking.dates,
            DateTime.now(),
          );
  }

  Receptionist? get employee => can(ReceptionPermission.personalProfile)
      ? _property.receptionist(staffId)
      : null;

  String? get propertyName =>
      can(ReceptionPermission.property) ? _property.profile.name : null;

  List<DemoBooking> get bookings => can(ReceptionPermission.bookings)
      ? List.unmodifiable(_property.bookings(_repository))
      : const [];

  List<OwnerEvent> get activity => can(ReceptionPermission.personalActivity)
      ? _property.events.reversed
            .where((event) => event.actor == staffId)
            .toList()
      : const [];

  List<
    ({String name, int available, int occupied, int reserved, int maintenance})
  >
  rooms(DateTime at) {
    if (!can(ReceptionPermission.availability)) return const [];
    final records = bookings;
    return [
      for (final room in _property.rooms)
        if (room.active ||
            _property.inventory(room, records, at, at).occupied > 0)
          _roomSnapshot(room, records, at),
    ];
  }

  ({String name, int available, int occupied, int reserved, int maintenance})
  _roomSnapshot(RoomType room, List<DemoBooking> records, DateTime at) {
    final inventory = _property.inventory(room, records, at, at);
    return (
      name: room.name,
      available: inventory.available,
      occupied: inventory.occupied,
      reserved: inventory.reserved,
      maintenance: inventory.maintenance,
    );
  }

  bool accept(DemoBooking booking) {
    if (!can(ReceptionPermission.decisions) ||
        !_property.ownsBooking(booking)) {
      return false;
    }
    final accepted = _repository.acceptStay(
      booking,
      actor: staffId,
      hasAvailability: () =>
          _property.canAccept(booking, _repository, DateTime.now()),
    );
    if (accepted) _property.recordReceptionDecision(staffId, booking);
    return accepted;
  }

  bool reject(DemoBooking booking, String reason) {
    if (!can(ReceptionPermission.decisions) ||
        !_property.ownsBooking(booking)) {
      return false;
    }
    final rejected = _repository.rejectStay(booking, reason, actor: staffId);
    if (rejected) _property.recordReceptionDecision(staffId, booking);
    return rejected;
  }
}
