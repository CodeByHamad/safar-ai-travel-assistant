import 'dart:async';

import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import 'property_deal.dart';
import 'owner_operations.dart';
import 'guest_house_management_repository.dart';
import 'guest_house_review_repository.dart';

const ownerPropertyName = 'Hunza Valley Guest House';
const _provider = 'Hunza Valley Hospitality';
const _image = 'guest_house';

typedef PropertyProfile = ({
  String name,
  String description,
  String address,
  String contact,
  String email,
  String amenities,
  String policies,
  String cover,
});

class RoomType {
  const RoomType({
    required this.id,
    required this.name,
    required this.units,
    required this.rate,
    required this.adults,
    required this.children,
    required this.beds,
    required this.photos,
    this.description = '',
    this.amenities = 'Wi-Fi, Breakfast, Parking',
    this.policies = 'Non-smoking room',
    this.active = true,
    this.roomNumber,
    bool? isPooled,
    this.category,
    this.advertisementPhoto,
  }) : isPooled = isPooled ?? (roomNumber == null);

  final String id;
  final String name;
  final int units;
  final int rate;
  final int adults;
  final int children;
  final String beds;
  final List<String> photos;
  final String description;
  final String amenities;
  final String policies;
  final bool active;
  final String? roomNumber;
  final bool isPooled;
  final RoomCategory? category;
  final String? advertisementPhoto;

  int get capacity => adults + children;
  String get image =>
      advertisementPhoto ?? (photos.isEmpty ? 'guest_room' : photos.first);

  RoomType copyWith({String? id, bool? active}) => RoomType(
    id: id ?? this.id,
    name: name,
    units: units,
    rate: rate,
    adults: adults,
    children: children,
    beds: beds,
    photos: photos,
    description: description,
    amenities: amenities,
    policies: policies,
    active: active ?? this.active,
    roomNumber: roomNumber,
    isPooled: isPooled,
    category: category,
    advertisementPhoto: advertisementPhoto,
  );
}

enum RoomCategory {
  standard('Standard'),
  deluxe('Deluxe'),
  basic('Basic');

  const RoomCategory(this.label);
  final String label;
}

const roomAmenities = [
  'Wi-Fi',
  'Air conditioning',
  'Heating',
  'Private bathroom',
  'Hot water',
  'Mountain view',
  'Balcony',
  'Television',
  'Breakfast',
  'Parking',
  'Room service',
  'Kitchenette',
  'Mini fridge',
  'Workspace',
];

class MaintenanceBlock {
  const MaintenanceBlock({
    required this.id,
    required this.room,
    required this.units,
    required this.reason,
    required this.start,
    required this.expectedEnd,
    this.notes = '',
    this.completedAt,
    this.cost = 0,
  });
  final String id, room, reason, notes;
  final int units;
  final DateTime start, expectedEnd;
  final DateTime? completedAt;
  final int cost;

  DateTime get end => completedAt != null && completedAt!.isBefore(expectedEnd)
      ? completedAt!
      : expectedEnd;
}

class DemoProperty extends ChangeNotifier {
  DemoProperty({
    required this.today,
    this.propertyId = id,
    bool seedReceptionists = false,
    this.persistRoom,
    this.persistProfile,
  }) : _maintenance = [
         if (propertyId == id)
           MaintenanceBlock(
             id: 'maintenance-1',
             room: 'standard',
             units: 2,
             reason: 'Plumbing inspection',
             start: today.subtract(const Duration(days: 1)),
             expectedEnd: today.add(const Duration(days: 2)),
           ),
       ],
       _campaigns = [
         if (propertyId == id)
           (
             id: 'summer-demo',
             title: 'Summer Escape',
             description: 'Save on a demo Hunza stay.',
             image: 'baltit',
             roomIds: const <String>{},
             kind: DealDiscount.percent,
             value: 20,
             start: today.subtract(const Duration(days: 7)),
             end: today.add(const Duration(days: 2)),
             minNights: 1,
             minRooms: 1,
             limit: null,
             stayStart: null,
             stayEnd: null,
             terms: '',
             published: true,
           ),
       ] {
    if (seedReceptionists) {
      _staff.addAll([
        (
          id: 'demo-reception-active',
          name: 'Amina Karim',
          email: 'amina@example.com',
          phone: '',
          propertyId: propertyId,
          joined: today,
          enabled: true,
        ),
        (
          id: 'demo-reception-disabled',
          name: 'Bilal Noor',
          email: 'bilal@example.com',
          phone: '',
          propertyId: propertyId,
          joined: today,
          enabled: false,
        ),
        (
          id: 'demo-reception-other',
          name: 'Sara Ali',
          email: 'sara@example.com',
          phone: '',
          propertyId: 'gilgit-demo',
          joined: today,
          enabled: true,
        ),
      ]);
    }
    _scheduleDealRefresh();
    if (!isDemoProperty) _rooms.clear();
  }

  final DateTime today;
  final String propertyId;
  final Future<RoomType> Function(RoomType room)? persistRoom;
  final Future<PropertyProfile> Function(
    PropertyProfile profile,
    String ownerName,
    String ownerEmail,
    int totalRooms,
  )?
  persistProfile;
  bool get isDemoProperty => propertyId == id;
  GuestHouseManagementRepository? managementRepository;
  GuestHouseReviewRepository? reviewRepository;
  final List<MaintenanceBlock> _maintenance;
  List<MaintenanceBlock> get maintenance => List.unmodifiable(_maintenance);
  final List<PropertyDeal> _campaigns;
  List<PropertyDeal> get campaigns => List.unmodifiable(_campaigns);
  final _endedDealIds = <String>{};

  bool isDealEnded(String id) => _endedDealIds.contains(id);
  final List<Receptionist> _staff = [];
  final List<OwnerEvent> _events = [];
  final Set<OwnerAlertTopic> _mutedAlerts = {};
  final Set<String> _readAlerts = {};
  String _ownerName = 'Guest House Owner';
  String _ownerEmail = '';
  String? _walkInBankQr;
  String _walkInAccount = '';

  String? get walkInBankQr => _walkInBankQr;
  String get walkInAccount => _walkInAccount;

  Future<void> saveWalkInPaymentDetails(String account, String? qr) async {
    final repository = managementRepository;
    if (repository != null)
      qr = await repository.savePaymentDetails(account, qr);
    _walkInAccount = account.trim();
    _walkInBankQr = qr;
    notifyListeners();
  }

  String get ownerName => _ownerName;
  String get ownerEmail => _ownerEmail;
  bool alertsEnabled(OwnerAlertTopic topic) => !_mutedAlerts.contains(topic);
  bool isAlertRead(String key) => _readAlerts.contains(key);

  Future<void> saveOwnerAccount(String name, String email) async {
    await managementRepository?.saveAccount(name, email);
    _ownerName = name.trim();
    _ownerEmail = email.trim();
    notifyListeners();
  }

  void restoreOwnerAccount(String name, String email) {
    _ownerName = name.trim();
    _ownerEmail = email.trim();
    notifyListeners();
  }

  Future<void> setAlertsEnabled(OwnerAlertTopic topic, bool enabled) async {
    final updated = {..._mutedAlerts};
    if (enabled) {
      updated.remove(topic);
    } else {
      updated.add(topic);
    }
    await managementRepository?.saveMutedAlerts(updated);
    _mutedAlerts
      ..clear()
      ..addAll(updated);
    notifyListeners();
  }

  void restoreManagement({
    Iterable<MaintenanceBlock>? maintenance,
    Iterable<PropertyDeal>? deals,
    Iterable<Receptionist>? staff,
    Iterable<OwnerEvent>? events,
    Map<String, dynamic>? settings,
  }) {
    if (maintenance != null) {
      _maintenance
        ..clear()
        ..addAll(maintenance);
    }
    if (deals != null) {
      _campaigns
        ..clear()
        ..addAll(deals);
    }
    if (staff != null) {
      _staff
        ..clear()
        ..addAll(staff);
    }
    if (events != null) {
      _events
        ..clear()
        ..addAll(events);
    }
    if (settings != null) {
      _ownerName = settings['ownerName'] as String? ?? _ownerName;
      _ownerEmail = settings['ownerEmail'] as String? ?? _ownerEmail;
      _walkInAccount = settings['walkInAccount'] as String? ?? '';
      _walkInBankQr = (settings['walkInQr'] as String?)?.isEmpty == true
          ? null
          : settings['walkInQr'] as String?;
      _mutedAlerts
        ..clear()
        ..addAll(
          ((settings['mutedAlerts'] as List<dynamic>?) ?? const [])
              .whereType<String>()
              .map(
                (name) => OwnerAlertTopic.values
                    .where((item) => item.name == name)
                    .firstOrNull,
              )
              .whereType<OwnerAlertTopic>(),
        );
      _readAlerts
        ..clear()
        ..addAll(
          ((settings['readAlertIds'] as List<dynamic>?) ?? const [])
              .whereType<String>(),
        );
    }
    _scheduleDealRefresh();
    notifyListeners();
  }

  Future<void> readAlerts(Iterable<String> keys) async {
    final updated = {..._readAlerts, ...keys};
    await managementRepository?.saveReadAlertIds(updated);
    _readAlerts.addAll(updated);
    notifyListeners();
  }

  int _staffSequence = 0;
  List<Receptionist> get staff => List.unmodifiable(_staff);
  List<OwnerEvent> get events => List.unmodifiable(_events);

  void _record(String label, {String? staffId}) {
    _events.add((
      label: label,
      actor: 'owner',
      date: DateTime.now(),
      staffId: staffId,
    ));
    final persist = managementRepository?.recordActivity(
      label,
      staffId: staffId,
    );
    if (persist != null) unawaited(persist.catchError((Object _) {}));
  }

  Future<bool> addReceptionist(String name, String email, String phone) async {
    name = name.trim();
    email = email.trim().toLowerCase();
    if (name.isEmpty ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
        _staff.any(
          (person) => person.propertyId == propertyId && person.email == email,
        )) {
      return false;
    }
    final staffId = 'receptionist-${++_staffSequence}';
    final person = (
      id: staffId,
      name: name,
      email: email,
      phone: phone.trim(),
      propertyId: propertyId,
      joined: DateTime.now(),
      enabled: managementRepository == null,
    );
    try {
      await managementRepository?.saveStaff(person);
    } catch (_) {
      return false;
    }
    _staff.add(person);
    _record('Staff account created · $name', staffId: staffId);
    notifyListeners();
    return true;
  }

  List<Receptionist> get propertyStaff =>
      staff.where((person) => person.propertyId == propertyId).toList();

  Receptionist? receptionist(String staffId) =>
      _staff.where((person) => person.id == staffId).firstOrNull;

  ReceptionAccess receptionAccess(String staffId) {
    final person = receptionist(staffId);
    if (person == null) return ReceptionAccess.removed;
    if (person.propertyId != propertyId) return ReceptionAccess.wrongProperty;
    return person.enabled ? ReceptionAccess.active : ReceptionAccess.disabled;
  }

  bool receptionistCan(String staffId, ReceptionPermission permission) =>
      permission.receptionistAllowed &&
      receptionAccess(staffId) == ReceptionAccess.active;

  void recordReceptionDecision(String staffId, DemoBooking booking) {
    if (!receptionistCan(staffId, ReceptionPermission.decisions) ||
        !ownsBooking(booking)) {
      return;
    }
    final decision = switch (booking.status) {
      DemoBookingStatus.rejected when booking.rejectedBy == staffId => (
        'Booking rejected',
        booking.rejectedAt,
      ),
      DemoBookingStatus.awaitingPayment when booking.acceptedBy == staffId => (
        'Booking accepted',
        booking.acceptedAt,
      ),
      _ => null,
    };
    if (decision == null || decision.$2 == null) return;
    final label = '${decision.$1} · ${booking.reference}';
    if (_events.any(
      (event) => event.actor == staffId && event.label == label,
    )) {
      return;
    }
    _events.add((
      label: label,
      actor: staffId,
      date: decision.$2!,
      staffId: staffId,
    ));
    final persist = managementRepository?.recordActivity(
      label,
      actor: staffId,
      staffId: staffId,
    );
    if (persist != null) unawaited(persist.catchError((Object _) {}));
    notifyListeners();
  }

  Future<void> setReceptionistEnabled(String staffId, bool enabled) async {
    final index = _staff.indexWhere(
      (person) => person.id == staffId && person.propertyId == propertyId,
    );
    if (index < 0 || _staff[index].enabled == enabled) return;
    final person = _staff[index];
    await managementRepository?.setStaffEnabled(staffId, enabled);
    _staff[index] = (
      id: person.id,
      name: person.name,
      email: person.email,
      phone: person.phone,
      propertyId: person.propertyId,
      joined: person.joined,
      enabled: enabled,
    );
    _record(
      'Staff account ${enabled ? 'enabled' : 'disabled'} · ${person.name}',
      staffId: staffId,
    );
    notifyListeners();
  }

  Future<void> removeReceptionist(String staffId) async {
    final index = _staff.indexWhere(
      (person) => person.id == staffId && person.propertyId == propertyId,
    );
    if (index < 0) return;
    final person = _staff[index];
    await managementRepository?.removeStaff(staffId);
    _staff.removeAt(index);
    _record('Staff account removed · ${person.name}', staffId: staffId);
    notifyListeners();
  }

  Timer? _dealRefresh;

  void _scheduleDealRefresh() {
    _dealRefresh?.cancel();
    final now = DateTime.now();
    DateTime? next;
    for (final deal in _campaigns.where(
      (deal) => deal.published && !isDealEnded(deal.id),
    )) {
      for (final boundary in [deal.start, deal.end]) {
        if (boundary.isAfter(now) &&
            (next == null || boundary.isBefore(next))) {
          next = boundary;
        }
      }
    }
    if (next != null) {
      _dealRefresh = Timer(next.difference(now), () {
        _scheduleDealRefresh();
        notifyListeners();
      });
    }
  }

  @override
  void dispose() {
    _dealRefresh?.cancel();
    super.dispose();
  }

  Future<void> saveDeal(PropertyDeal deal) async {
    if (managementRepository != null)
      deal = await managementRepository!.saveDeal(deal);
    final index = _campaigns.indexWhere((entry) => entry.id == deal.id);
    final wasEnded = _endedDealIds.remove(deal.id);
    if (deal.published &&
        (wasEnded || index < 0 || !_campaigns[index].published)) {
      _record('Deal published · ${deal.title}');
    }
    if (index < 0) {
      _campaigns.add(deal);
    } else {
      _campaigns[index] = deal;
    }
    _scheduleDealRefresh();
    notifyListeners();
  }

  bool canEndDeal(PropertyDeal deal, DateTime now) =>
      deal.published && !isDealEnded(deal.id) && now.isBefore(deal.end);

  Future<bool> endDeal(String id) async {
    for (final deal in _campaigns) {
      if (deal.id != id || !canEndDeal(deal, DateTime.now())) continue;
      await managementRepository?.endDeal(id);
      _endedDealIds.add(id);
      _record('Deal ended · ${deal.title}');
      _scheduleDealRefresh();
      notifyListeners();
      return true;
    }
    return false;
  }

  Iterable<PropertyDeal> publishedDeals(DateTime now) => campaigns.where(
    (deal) =>
        deal.published &&
        !isDealEnded(deal.id) &&
        !now.isBefore(deal.start) &&
        now.isBefore(deal.end) &&
        activeRooms.any(
          (room) => deal.roomIds.isEmpty || deal.roomIds.contains(room.id),
        ),
  );

  Iterable<PropertyDeal> activeDeals(
    DateTime now,
    DemoBookingRepository repository,
  ) => publishedDeals(now).where(
    (deal) =>
        deal.limit == null ||
        bookings(repository)
                .where(
                  (booking) =>
                      booking.details?.promotionId == deal.id &&
                      booking.status != DemoBookingStatus.cancelled &&
                      booking.status != DemoBookingStatus.rejected &&
                      booking.status != DemoBookingStatus.expired,
                )
                .length <
            deal.limit!,
  );

  PropertyDeal? bestDeal(
    RoomType room,
    DateTimeRange stay,
    int nights,
    int units,
    DemoBookingRepository repository,
    DateTime now,
  ) {
    PropertyDeal? best;
    final quantity = nights * units;
    for (final deal in activeDeals(now, repository)) {
      if ((deal.roomIds.isNotEmpty && !deal.roomIds.contains(room.id)) ||
          nights < deal.minNights ||
          units < deal.minRooms ||
          (deal.stayStart != null &&
              DateUtils.dateOnly(stay.start).isBefore(deal.stayStart!)) ||
          (deal.stayEnd != null &&
              DateUtils.dateOnly(stay.end).isAfter(deal.stayEnd!))) {
        continue;
      }
      if (best == null ||
          dealSavings(deal, room.rate, quantity) >
              dealSavings(best, room.rate, quantity)) {
        best = deal;
      }
    }
    return best;
  }

  static const id = 'hunza-valley-demo';
  PropertyProfile profile = const (
    name: ownerPropertyName,
    description: 'A mountain guest house in Karimabad with valley views and breakfast served each morning.',
    address: 'Karimabad, Hunza',
    contact: '',
    email: '',
    amenities: 'AC, Heater, Wi-Fi, Breakfast, Parking, Mountain view',
    policies: 'Check-in from 2 PM. Check-out by 11 AM. Free demo cancellation up to 48 hours before arrival.',
    cover: 'guest_exterior',
  );

  final List<RoomType> _rooms = [
    const RoomType(
      id: 'standard',
      name: 'Standard Room',
      units: 20,
      rate: 6500,
      adults: 2,
      children: 0,
      beds: '1 queen bed',
      photos: ['room_standard_cover', 'room_standard_detail'],
    ),
    const RoomType(
      id: 'deluxe',
      name: 'Deluxe Room',
      units: 15,
      rate: 8000,
      adults: 2,
      children: 1,
      beds: '1 king bed',
      photos: ['room_deluxe_cover', 'room_deluxe_detail'],
    ),
    const RoomType(
      id: 'family',
      name: 'Family Room',
      units: 5,
      rate: 9000,
      adults: 2,
      children: 2,
      beds: '1 queen bed and 2 single beds',
      photos: ['room_family_cover', 'room_family_detail'],
    ),
  ];

  int _roomSequence = 0;
  List<RoomType> get rooms => List.unmodifiable(_rooms);
  Iterable<RoomType> get activeRooms => rooms.where((room) => room.active);

  int? _registeredRoomTotal;
  double _rating = 0;
  int _reviewCount = 0;
  double get rating => isDemoProperty
      ? DemoProperty.guestRatings.reduce((a, b) => a + b) /
            DemoProperty.guestRatings.length
      : _rating;
  int get reviewCount =>
      isDemoProperty ? DemoProperty.guestRatings.length : _reviewCount;

  void restoreReviewAggregate(Iterable<GuestHouseReview> reviews) {
    final visible = reviews
        .where(
          (review) =>
              review.status == 'published' || review.status == 'reported',
        )
        .toList();
    _reviewCount = visible.length;
    _rating = visible.isEmpty
        ? 0
        : visible.fold<int>(0, (sum, review) => sum + review.stars) /
              visible.length;
    notifyListeners();
  }

  int? get registeredRoomTotal => _registeredRoomTotal;
  Iterable<RoomType> get numberedRooms => rooms.where((room) => !room.isPooled);

  void saveProfile(PropertyProfile value, {int? totalRooms}) {
    profile = value;
    if (totalRooms != null) _registeredRoomTotal = totalRooms;
    notifyListeners();
  }

  void restoreProfile(PropertyProfile value, {int? totalRooms}) {
    profile = value;
    _registeredRoomTotal = totalRooms;
    notifyListeners();
  }

  Future<void> saveRoom(RoomType value) async {
    final index = _rooms.indexWhere((room) => room.id == value.id);
    late final RoomType saved;
    if (index < 0) {
      saved = value.copyWith(id: 'room-${++_roomSequence}');
    } else {
      if (_rooms[index].rate != value.rate) {
        _record('Room price updated · ${value.name}');
      }
      saved = value;
    }
    final persist = persistRoom;
    final persisted = persist == null ? saved : await persist(saved);
    if (index < 0) {
      _rooms.add(persisted);
    } else {
      _rooms[index] = persisted;
    }
    notifyListeners();
  }

  void restoreRooms(Iterable<RoomType> rooms) {
    final restored = rooms.toList();
    _rooms
      ..clear()
      ..addAll(restored);
    _roomSequence = restored
        .map((room) => int.tryParse(room.id.replaceFirst('room-', '')) ?? 0)
        .fold(0, (latest, current) => current > latest ? current : latest);
    notifyListeners();
  }

  Iterable<DemoBooking> bookings(DemoBookingRepository repository) =>
      repository.forStay(
        isDemoProperty ? ownerPropertyName : profile.name,
        propertyId: propertyId,
      );

  bool matchesRoom(DemoBooking booking, RoomType room) =>
      booking.details?.roomTypeId == null
      ? booking.details?.option == room.name
      : booking.details!.roomTypeId == room.id;

  bool ownsBooking(DemoBooking booking) =>
      booking.needsOwnerApproval &&
      (booking.details?.propertyId == propertyId ||
          (booking.details?.propertyId == null &&
              booking.service ==
                  (isDemoProperty ? ownerPropertyName : profile.name)));

  bool canCheckIn(
    DemoBooking booking,
    DemoBookingRepository repository,
    DateTime now,
  ) {
    final room = roomFor(booking);
    if (room == null) return false;
    final totals = inventory(room, bookings(repository), now, now);
    return totals.occupied +
            totals.maintenance +
            booking.details!.inventoryUnits <=
        room.units;
  }

  Future<bool> saveMaintenance(
    MaintenanceBlock block,
    DemoBookingRepository repository,
  ) async {
    final room = rooms.where((room) => room.id == block.room).firstOrNull;
    if (room == null ||
        block.units <= 0 ||
        !block.expectedEnd.isAfter(block.start)) {
      return false;
    }
    final now = DateTime.now();
    final records = bookings(repository);
    for (
      var day = DateUtils.dateOnly(block.start);
      day.isBefore(block.expectedEnd);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final totals = inventory(
        room,
        records,
        day,
        now,
        excludingMaintenance: block.id,
      );
      if (block.units + totals.occupied + totals.reserved + totals.maintenance >
          room.units) {
        return false;
      }
    }
    try {
      await managementRepository?.saveMaintenance(block);
    } catch (_) {
      return false;
    }
    final index = _maintenance.indexWhere((item) => item.id == block.id);
    if (index < 0) {
      _record('Maintenance created · ${room.name}');
      _maintenance.add(block);
    } else {
      _maintenance[index] = block;
    }
    notifyListeners();
    return true;
  }

  Future<void> completeMaintenance(MaintenanceBlock block) async {
    final index = _maintenance.indexWhere((item) => item.id == block.id);
    if (index < 0 || _maintenance[index].completedAt != null) return;
    final completedAt = DateTime.now();
    await managementRepository?.completeMaintenance(block, completedAt);
    _maintenance[index] = MaintenanceBlock(
      id: block.id,
      room: block.room,
      units: block.units,
      reason: block.reason,
      start: block.start,
      expectedEnd: block.expectedEnd,
      notes: block.notes,
      completedAt: completedAt,
      cost: block.cost,
    );
    notifyListeners();
  }

  RoomType? roomFor(DemoBooking booking) =>
      _rooms.where((room) => matchesRoom(booking, room)).firstOrNull;

  List<String> roomNumbersFor(DemoBooking booking) {
    if (booking.assignedRoomNumbers.isNotEmpty) {
      return booking.assignedRoomNumbers;
    }
    final room = roomFor(booking);
    return room?.isPooled == false && room?.roomNumber != null
        ? [room!.roomNumber!]
        : const [];
  }

  bool roomNumbersAvailable(
    RoomType room,
    List<String> numbers,
    Iterable<DemoBooking> records,
    DateTimeRange dates,
    DateTime now,
  ) {
    final requested = numbers
        .map((number) => number.trim().toUpperCase())
        .toSet();
    if (_rooms.any(
      (other) =>
          other.id != room.id &&
          !other.isPooled &&
          requested.contains(other.roomNumber?.trim().toUpperCase()),
    )) {
      return false;
    }
    final start = DateUtils.dateOnly(dates.start);
    final end = DateUtils.dateOnly(dates.end);
    return !records.any((booking) {
      final ongoing = booking.status == DemoBookingStatus.ongoing;
      if (!ongoing &&
          booking.status != DemoBookingStatus.confirmed &&
          booking.status != DemoBookingStatus.awaitingPayment) {
        return false;
      }
      final overlaps =
          DateUtils.dateOnly(booking.dates.start).isBefore(end) &&
          DateUtils.dateOnly(booking.dates.end).isAfter(start);
      final occupiedToday =
          ongoing &&
          !DateUtils.dateOnly(now).isBefore(start) &&
          DateUtils.dateOnly(now).isBefore(end);
      final overdue =
          ongoing &&
          !booking.dates.end.isAfter(now) &&
          DateUtils.dateOnly(now).isBefore(end);
      return (overlaps || occupiedToday || overdue) &&
          roomNumbersFor(booking)
              .any((number) => requested.contains(number.trim().toUpperCase()));
    });
  }

  int availableForStay(
    RoomType room,
    Iterable<DemoBooking> records,
    DateTimeRange dates,
    DateTime now,
  ) {
    if (!room.active) return 0;
    final end = DateUtils.dateOnly(dates.end);
    var available = room.units;
    for (
      var day = DateUtils.dateOnly(dates.start);
      day.isBefore(end);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final units = inventory(room, records, day, now).available;
      if (units < available) available = units;
    }
    return available;
  }

  bool canAccept(
    DemoBooking booking,
    DemoBookingRepository repository,
    DateTime now,
  ) {
    if (!bookings(repository).contains(booking) ||
        !booking.dates.end.isAfter(now)) {
      return false;
    }
    final room = roomFor(booking);
    final draft = booking.details;
    return room != null &&
        draft != null &&
        draft.inventoryUnits > 0 &&
        (draft.guestCount ?? 1) <= draft.inventoryUnits * room.capacity &&
        draft.inventoryUnits <=
            availableForStay(room, bookings(repository), booking.dates, now);
  }

  ({int occupied, int reserved, int maintenance, int available}) inventory(
    RoomType room,
    Iterable<DemoBooking> records,
    DateTime day,
    DateTime now, {
    String? excludingMaintenance,
  }) {
    final date = DateUtils.dateOnly(day);
    final next = DateTime(date.year, date.month, date.day + 1);
    final matching = records.where((booking) => matchesRoom(booking, room));
    bool overlaps(DemoBooking booking) =>
        !date.isBefore(DateUtils.dateOnly(booking.dates.start)) &&
        date.isBefore(DateUtils.dateOnly(booking.dates.end));

    int units(Iterable<DemoBooking> bookings) => bookings.fold(
      0,
      (sum, booking) => sum + (booking.details?.inventoryUnits ?? 0),
    );
    final occupied = units(
      matching.where(
        (booking) =>
            booking.status == DemoBookingStatus.ongoing &&
            (DateUtils.isSameDay(date, now) ||
                overlaps(booking) ||
                (booking.dates.end.isBefore(now) &&
                    !date.isBefore(DateUtils.dateOnly(now)))),
      ),
    );
    final reserved = units(
      matching.where(
        (booking) =>
            (booking.status == DemoBookingStatus.confirmed ||
                booking.status == DemoBookingStatus.awaitingPayment) &&
            overlaps(booking),
      ),
    );
    final blocked = maintenance
        .where(
          (item) =>
              item.id != excludingMaintenance &&
              item.room == room.id &&
              item.start.isBefore(next) &&
              item.end.isAfter(date) &&
              !(item.completedAt != null &&
                  !date.isBefore(DateUtils.dateOnly(item.completedAt!))),
        )
        .fold(0, (sum, item) => sum + item.units);

    return (
      occupied: occupied,
      reserved: reserved,
      maintenance: blocked,
      available: room.active
          ? (room.units - occupied - reserved - blocked).clamp(0, room.units)
          : 0,
    );
  }

  int minimumUnits(RoomType room, Iterable<DemoBooking> records, DateTime now) {
    final matching = records.where((booking) => matchesRoom(booking, room));
    final sampleDays = {
      DateUtils.dateOnly(now),
      for (final booking in matching) ...[
        DateUtils.dateOnly(booking.dates.start),
        DateUtils.dateOnly(booking.dates.end),
      ],
      for (final item in maintenance.where((item) => item.room == room.id))
        DateUtils.dateOnly(item.start),
    };
    return sampleDays
        .where((date) => !date.isBefore(DateUtils.dateOnly(now)))
        .map((date) {
          final totals = inventory(room, matching, date, now);
          return totals.occupied + totals.reserved + totals.maintenance;
        })
        .fold(0, (highest, units) => units > highest ? units : highest);
  }

  static const guestRatings = [5, 5, 5, 4, 5];

  List<DemoBooking> seedBookings() {
    if (!isDemoProperty) return [];
    DateTime date(int offset, int hour) =>
        DateTime(today.year, today.month, today.day + offset, hour);

    DemoBooking stay(
      String reference,
      String guest,
      int roomIndex,
      int units,
      int arrival,
      int departure,
      DemoBookingStatus status, {
      DateTime? paid,
      DateTime? checkIn,
      DateTime? checkOut,
    }) {
      final room = rooms[roomIndex];
      final dates = DateTimeRange(
        start: date(arrival, 14),
        end: date(departure, 11),
      );
      final draft = ReservationDraft(
        service: (
          kind: ReservationKind.stay,
          name: ownerPropertyName,
          provider: _provider,
          location: 'Karimabad, Hunza',
          image: _image,
          rate: room.rate,
          promotionPercent: 0,
          policy: 'Demo cancellation is free up to 48 hours before arrival.',
        ),
        dates: dates,
        option: room.name,
        propertyId: propertyId,
        roomTypeId: room.id,
        guestCount: units * 2,
        traveler: guest,
        specifications: ['$units room(s) · ${departure - arrival} night(s)'],
        requests: '',
        inventoryUnits: units,
        rate: room.rate,
        quantity: units * (departure - arrival),
        unit: 'room-night',
      );
      return DemoBooking(
        service: ownerPropertyName,
        dates: dates,
        unitPrice: draft.rate,
        quantity: draft.quantity,
        unit: draft.unit,
        reference: reference,
        details: draft,
        ownerSample: true,
        initialStatus: status,
        paymentDeadline: status == DemoBookingStatus.awaitingPayment
            ? DateTime.now().add(const Duration(minutes: 30))
            : null,
        requestedAt: date(arrival - 4, 10),
        paidAt: paid,
        checkedInAt: checkIn,
        checkedOutAt: checkOut,
      );
    }

    return [
      stay(
        'GH-DEMO-101',
        'Ayesha R.',
        0,
        3,
        -2,
        0,
        DemoBookingStatus.ongoing,
        paid: date(-3, 10),
        checkIn: date(-2, 15),
      ),
      stay(
        'GH-DEMO-102',
        'Amir K.',
        1,
        2,
        -3,
        -1,
        DemoBookingStatus.ongoing,
        paid: date(-4, 10),
        checkIn: date(-3, 14),
      ),
      stay(
        'GH-DEMO-103',
        'Fatima S.',
        1,
        3,
        -1,
        2,
        DemoBookingStatus.ongoing,
        paid: date(-2, 10),
        checkIn: date(-1, 14),
      ),
      stay(
        'GH-DEMO-104',
        'Bilal A.',
        0,
        2,
        0,
        3,
        DemoBookingStatus.confirmed,
        paid: date(-1, 10),
      ),
      stay(
        'GH-DEMO-105',
        'Zara N.',
        2,
        1,
        0,
        2,
        DemoBookingStatus.confirmed,
        paid: date(-1, 11),
      ),
      stay(
        'GH-DEMO-106',
        'Sara M.',
        0,
        1,
        0,
        1,
        DemoBookingStatus.awaitingPayment,
      ),
      stay('GH-DEMO-107', 'Hamza S.', 2, 1, 2, 5, DemoBookingStatus.pending),
      stay('GH-DEMO-108', 'Noor H.', 1, 1, 4, 6, DemoBookingStatus.pending),
      stay(
        'GH-DEMO-109',
        'Omar T.',
        0,
        2,
        -5,
        -3,
        DemoBookingStatus.completed,
        paid: date(-6, 10),
        checkIn: date(-5, 15),
        checkOut: date(-3, 10),
      ),
    ];
  }
}

class OwnerDashboardData {
  OwnerDashboardData(this.property, Iterable<DemoBooking> bookings, this.now)
    : bookings = bookings.toList();

  final DemoProperty property;
  final List<DemoBooking> bookings;
  final DateTime now;
  double get rating => property.rating;
  int get reviewCount => property.reviewCount;

  bool _today(DateTime date) => DateUtils.isSameDay(now, date);
  bool _thisMonth(DateTime date) =>
      now.year == date.year && now.month == date.month;
  bool _includesToday(DateTimeRange dates) =>
      !DateUtils.dateOnly(now).isBefore(DateUtils.dateOnly(dates.start)) &&
      DateUtils.dateOnly(now).isBefore(DateUtils.dateOnly(dates.end));

  Iterable<DemoBooking> get pending =>
      bookings.where((b) => b.status == DemoBookingStatus.pending);
  Iterable<DemoBooking> get occupied =>
      bookings.where((b) => b.status == DemoBookingStatus.ongoing);
  Iterable<DemoBooking> get overdue =>
      occupied.where((b) => b.dates.end.isBefore(now));
  Iterable<DemoBooking> get reserved => bookings.where(
    (b) =>
        (b.status == DemoBookingStatus.confirmed ||
            b.status == DemoBookingStatus.awaitingPayment) &&
        _includesToday(b.dates),
  );
  Iterable<DemoBooking> get arrivals => bookings.where(
    (b) =>
        (b.status == DemoBookingStatus.confirmed ||
            b.status == DemoBookingStatus.ongoing) &&
        _today(b.dates.start),
  );
  Iterable<DemoBooking> get departures => bookings.where(
    (b) =>
        (b.status == DemoBookingStatus.ongoing ||
            b.status == DemoBookingStatus.completed) &&
        _today(b.dates.end),
  );

  int _units(Iterable<DemoBooking> records) => records.fold(
    0,
    (sum, booking) => sum + (booking.details?.inventoryUnits ?? 0),
  );
  int get occupiedUnits => _units(occupied);
  int get reservedUnits => _units(reserved);
  int get totalUnits => property.rooms.fold(0, (sum, room) => sum + room.units);
  int get maintenanceUnits => property.maintenance
      .where((block) => !now.isBefore(block.start) && now.isBefore(block.end))
      .fold(0, (sum, block) => sum + block.units);
  int get availableUnits => property.activeRooms.fold(
    0,
    (sum, room) => sum + property.inventory(room, bookings, now, now).available,
  );

  int get inactiveUnits => property.rooms.where((room) => !room.active).fold(
    0,
    (sum, room) {
      final totals = property.inventory(room, bookings, now, now);
      return sum +
          (room.units - totals.occupied - totals.reserved - totals.maintenance)
              .clamp(0, room.units);
    },
  );
  int get occupancyPercent => (occupiedUnits * 100 / totalUnits).round();
  int get roomTypeConflicts => property.rooms
      .where(
        (room) =>
            _units(occupied.where((b) => property.matchesRoom(b, room))) +
                _units(reserved.where((b) => property.matchesRoom(b, room))) +
                property.maintenance
                    .where(
                      (block) =>
                          block.room == room.id &&
                          !now.isBefore(block.start) &&
                          now.isBefore(block.end),
                    )
                    .fold(0, (sum, block) => sum + block.units) >
            room.units,
      )
      .length;
  int get monthlyRevenue => bookings
      .where(
        (booking) =>
            booking.remote &&
            booking.paidAt != null &&
            (booking.source == DemoBookingSource.walkIn ||
                booking.paymentVerifiedBy != null) &&
            _thisMonth(booking.paidAt!),
      )
      .fold(0, (sum, booking) => sum + booking.total);
  int get monthlyBookings => bookings
      .where((booking) => booking.remote && _thisMonth(booking.requestedAt))
      .length;
  Iterable<PropertyDeal> get activeCampaigns => property.publishedDeals(now);
  int get expiringCampaigns => activeCampaigns
      .where((deal) => deal.end.difference(now) <= const Duration(days: 3))
      .length;

  List<({String label, DateTime date, DemoBooking booking, IconData icon})>
  get activity {
    final events = [
      for (final booking in bookings.where((booking) => booking.remote)) ...[
        (
          label: booking.source == DemoBookingSource.walkIn
              ? 'Walk-in registered'
              : 'Booking requested',
          date: booking.requestedAt,
          booking: booking,
          icon: Icons.event_note_outlined,
        ),
        if (booking.paidAt case final paid?)
          if (booking.source == DemoBookingSource.walkIn ||
              booking.paymentVerifiedBy != null)
            (
              label: 'Payment verified',
              date: paid,
              booking: booking,
              icon: Icons.payments_outlined,
            ),
        if (booking.checkedInAt case final arrival?)
          (
            label: 'Guest checked in',
            date: arrival,
            booking: booking,
            icon: Icons.login,
          ),
        if (booking.checkedOutAt case final departure?)
          (
            label: 'Guest checked out',
            date: departure,
            booking: booking,
            icon: Icons.logout,
          ),
      ],
    ]..sort((a, b) => b.date.compareTo(a.date));
    return events.take(3).toList();
  }
}
