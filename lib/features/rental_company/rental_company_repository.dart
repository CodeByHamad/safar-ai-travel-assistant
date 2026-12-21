import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import '../auth/registration_cover_uploader.dart';
import 'rental_company_firestore_repository.dart';
import 'rental_company_models.dart';

class RentalCompanyRepository extends ChangeNotifier {
  RentalCompanyRepository() {
    final now = DateUtils.dateOnly(DateTime.now());
    vehicles = [
      RentalVehicle(
        id: 'v1',
        name: 'Toyota Land Cruiser',
        make: 'Toyota',
        model: 'Land Cruiser V8',
        year: 2023,
        registration: 'GLT-23-4581',
        category: 'Premium SUV',
        image: 'rental_cross',
        dailyRate: 28000,
        seats: 7,
        transmission: 'Automatic',
        fuel: 'Petrol',
        status: RentalVehicleStatus.rented,
        odometer: 48620,
        photos: ['rental_cross', 'car'],
      ),
      RentalVehicle(
        id: 'v2',
        name: 'Toyota Prado',
        make: 'Toyota',
        model: 'Prado TX',
        year: 2022,
        registration: 'GLT-22-0914',
        category: 'SUV',
        image: 'car',
        dailyRate: 22000,
        seats: 7,
        transmission: 'Automatic',
        fuel: 'Diesel',
        status: RentalVehicleStatus.available,
        odometer: 39200,
        photos: ['car', 'rental_cross'],
      ),
      RentalVehicle(
        id: 'v3',
        name: 'Suzuki Alto',
        make: 'Suzuki',
        model: 'Alto VXL',
        year: 2024,
        registration: 'GLT-24-7762',
        category: 'Economy',
        image: 'rental_alto',
        dailyRate: 6500,
        seats: 4,
        transmission: 'Automatic',
        fuel: 'Petrol',
        status: RentalVehicleStatus.reserved,
        odometer: 12450,
        photos: ['rental_alto', 'car'],
      ),
      RentalVehicle(
        id: 'v4',
        name: 'Toyota Fortuner',
        make: 'Toyota',
        model: 'Fortuner Legender',
        year: 2023,
        registration: 'GLT-23-3208',
        category: 'Premium SUV',
        image: 'rental_cross',
        dailyRate: 25000,
        seats: 7,
        transmission: 'Automatic',
        fuel: 'Diesel',
        status: RentalVehicleStatus.available,
        odometer: 27100,
        photos: ['rental_cross'],
      ),
      RentalVehicle(
        id: 'v5',
        name: 'Honda BR-V',
        make: 'Honda',
        model: 'BR-V i-VTEC',
        year: 2022,
        registration: 'GLT-22-6305',
        category: 'Family',
        image: 'car',
        dailyRate: 12500,
        seats: 7,
        transmission: 'Manual',
        fuel: 'Petrol',
        status: RentalVehicleStatus.maintenance,
        odometer: 56100,
        photos: ['car'],
      ),
      RentalVehicle(
        id: 'v6',
        name: 'Suzuki Alto',
        make: 'Suzuki',
        model: 'Alto VXR',
        year: 2021,
        registration: 'GLT-21-1152',
        category: 'Economy',
        image: 'rental_alto',
        dailyRate: 5500,
        seats: 4,
        transmission: 'Manual',
        fuel: 'Petrol',
        status: RentalVehicleStatus.available,
        odometer: 63800,
        photos: ['rental_alto'],
      ),
    ];
    bookings = [
      RentalBooking(
        id: 'SF-24081',
        customer: 'Ayesha Khan',
        phone: '+92 300 1234567',
        email: 'ayesha@example.com',
        vehicleId: 'v2',
        pickup: 'Gilgit Airport',
        dropoff: 'Hunza Serena Inn',
        start: now.add(const Duration(days: 1, hours: 9)),
        end: now.add(const Duration(days: 4, hours: 17)),
        status: RentalBookingStatus.pending,
        paymentStatus: 'Advance received',
        withDriver: true,
      ),
      RentalBooking(
        id: 'SF-24079',
        customer: 'Hamza Ali',
        phone: '+92 321 9876543',
        email: 'hamza@example.com',
        vehicleId: 'v3',
        pickup: 'Gilgit Bus Terminal',
        dropoff: 'Gilgit Bus Terminal',
        start: now.add(const Duration(days: 2, hours: 10)),
        end: now.add(const Duration(days: 5, hours: 16)),
        status: RentalBookingStatus.confirmed,
        paymentStatus: 'Paid',
        withDriver: false,
      ),
      RentalBooking(
        id: 'SF-24076',
        customer: 'Omar Siddiqui',
        phone: '+92 333 5550182',
        email: 'omar@example.com',
        vehicleId: 'v1',
        pickup: 'Gilgit Airport',
        dropoff: 'Gilgit Airport',
        start: now.subtract(const Duration(days: 1)),
        end: now.add(const Duration(days: 1)),
        status: RentalBookingStatus.active,
        paymentStatus: 'Paid',
        withDriver: true,
        startOdometer: 48210,
        handoverNotes:
            'Clean exterior, fuel 80%, spare tyre and toolkit checked.',
      ),
      RentalBooking(
        id: 'SF-24065',
        customer: 'Fatima Noor',
        phone: '+92 312 7002221',
        email: 'fatima@example.com',
        vehicleId: 'v4',
        pickup: 'Hunza Valley Guest House',
        dropoff: 'Gilgit Airport',
        start: now.subtract(const Duration(days: 9)),
        end: now.subtract(const Duration(days: 6)),
        status: RentalBookingStatus.completed,
        paymentStatus: 'Paid',
        withDriver: true,
      ),
    ];
    handovers['SF-24076'] = VehicleInspection(
      bookingId: 'SF-24076',
      odometer: 48210,
      fuelPercent: 80,
      exterior: 'Good',
      interior: 'Good',
      damage: 'Small scratch on rear bumper',
      accessories: ['Spare tyre', 'Toolkit', 'Jack', 'First aid kit'],
      notes: 'Vehicle handed over clean with fuel at 80%.',
      createdAt: now.subtract(const Duration(days: 1)),
    );
    maintenance = [
      MaintenanceRecord(
        id: 'm1',
        vehicleId: 'v5',
        title: 'Brake pads & inspection',
        date: now,
        odometer: 56100,
        estimatedCost: 18500,
        status: 'In progress',
        notes: 'Gilgit Auto Care',
      ),
      MaintenanceRecord(
        id: 'm2',
        vehicleId: 'v1',
        title: 'Scheduled oil service',
        date: now.add(const Duration(days: 3)),
        odometer: 50000,
        estimatedCost: 12000,
        status: 'Scheduled',
      ),
    ];
    campaigns = [
      RentalCampaign(
        id: 'c1',
        title: 'Summer Hunza Adventure',
        description: 'Save on scenic drives through the valley.',
        discount: 15,
        image: 'rental_cross',
        start: now.subtract(const Duration(days: 4)),
        end: now.add(const Duration(days: 18)),
      ),
      RentalCampaign(
        id: 'c2',
        title: 'Family Road Trip',
        description: 'A little more room for the whole family.',
        discount: 10,
        image: 'car',
        start: now.subtract(const Duration(days: 1)),
        end: now.add(const Duration(days: 30)),
      ),
    ];
    notifications = [
      RentalNotification(
        id: 'n1',
        title: 'New booking request',
        body: 'Ayesha Khan requested a Toyota Prado.',
        time: now,
        icon: Icons.event_available_outlined,
        bookingId: 'SF-24081',
      ),
      RentalNotification(
        id: 'n2',
        title: 'Return due tomorrow',
        body: 'Omar Siddiqui is due to return the Land Cruiser.',
        time: now.subtract(const Duration(hours: 2)),
        icon: Icons.key_outlined,
        bookingId: 'SF-24076',
      ),
      RentalNotification(
        id: 'n3',
        title: 'Service reminder',
        body: 'Toyota Land Cruiser is approaching its service interval.',
        time: now.subtract(const Duration(days: 1)),
        icon: Icons.build_outlined,
        vehicleId: 'v1',
      ),
    ];
  }

  final company = RentalCompany(
    name: 'Karakoram Auto Rentals',
    location: 'Gilgit–Hunza, Pakistan',
    phone: '+92 5811 555 014',
    email: 'hello@karakoramauto.pk',
    address: 'Airport Road, Gilgit, Pakistan',
    description:
        'Reliable rides and local drivers for exploring the Karakoram region.',
    operatingLocations: ['Gilgit', 'Hunza', 'Skardu'],
    ownerName: 'Ahmad Khan',
    ownerEmail: 'ahmad@karakoramauto.pk',
    ownerPhone: '+92 300 123 4567',
    fleetSize: 6,
    workingHours: 'Open daily · 8:00 AM – 9:00 PM',
  );
  String get companyName => company.name;
  String get location => company.location;
  String? get ownerUid => _management?.ownerUid;
  double get rating => company.rating;
  int get reviews => company.reviews;
  late final List<RentalVehicle> vehicles;
  late final List<RentalBooking> bookings;
  late final List<MaintenanceRecord> maintenance;
  late final List<RentalCampaign> campaigns;
  late final List<RentalNotification> notifications;
  final Map<String, VehicleInspection> handovers = {};
  final Map<String, VehicleInspection> returns = {};
  RentalCompanyFirestoreRepository? _management;
  Future<void> _persistenceQueue = Future<void>.value();
  bool _persistenceFailed = false;

  void attachManagementRepository(RentalCompanyFirestoreRepository repository) {
    _management = repository;
    // Never retain sample data (or the previous owner's records) while loading
    // a real account, including when the network request subsequently fails.
    vehicles.clear();
    bookings.clear();
    maintenance.clear();
    campaigns.clear();
    notifications.clear();
    handovers.clear();
    returns.clear();
    company.fleetSize = 0;
  }

  void restorePersistentData(RentalCompanyData data) {
    vehicles
      ..clear()
      ..addAll(data.vehicles);
    bookings
      ..clear()
      ..addAll(data.bookings);
    maintenance
      ..clear()
      ..addAll(data.maintenance);
    campaigns
      ..clear()
      ..addAll(data.campaigns);
    notifications
      ..clear()
      ..addAll(data.notifications);
    if (data.workingHours != null) company.workingHours = data.workingHours!;
    handovers.clear();
    returns.clear();
    for (final entry in data.inspections.entries) {
      if (entry.key.startsWith('handover:')) {
        handovers[entry.value.bookingId] = entry.value;
      } else if (entry.key.startsWith('return:')) {
        returns[entry.value.bookingId] = entry.value;
      }
    }
    company.fleetSize = vehicles.length;
    notifyListeners();
  }

  void restoreWalkInSettings({required String account, String? qr}) {
    company.walkInAccount = account;
    company.walkInBankQr = qr;
    notifyListeners();
  }

  void restoreBookings(Iterable<RentalBooking> values) {
    for (final booking in values) {
      if (booking.source != RentalBookingSource.online ||
          booking.status != RentalBookingStatus.pending)
        continue;
      final id = 'request_${booking.id}';
      if (notifications.any((item) => item.id == id)) continue;
      final notification = RentalNotification(
        id: id,
        title: 'New booking request',
        body:
            '${booking.customer} requested ${maybeVehicle(booking.vehicleId)?.name ?? 'a vehicle'}.',
        time: DateTime.now(),
        icon: Icons.event_available_outlined,
        bookingId: booking.id,
      );
      notifications.insert(0, notification);
      _persist((repo) => repo.saveNotification(notification));
    }
    bookings
      ..clear()
      ..addAll(values);
    notifyListeners();
  }

  void restoreVehicles(Iterable<RentalVehicle> values) {
    vehicles
      ..clear()
      ..addAll(values);
    company.fleetSize = vehicles.length;
    notifyListeners();
  }

  void _persist(
    Future<void> Function(RentalCompanyFirestoreRepository) action,
  ) {
    final management = _management;
    if (management == null) return;
    _persistenceFailed = false;
    _persistenceQueue = _persistenceQueue
        .then((_) => action(management))
        .catchError((Object error, StackTrace stack) {
          _persistenceFailed = true;
          debugPrint('Rental company data could not be persisted: $error');
        });
  }

  Future<bool> flushPersistence() async {
    await _persistenceQueue;
    return !_persistenceFailed;
  }

  String vehicleSaveErrorMessage(Object error) {
    if (error is RegistrationCoverException) return error.message;
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' => 'Firestore denied the vehicle save. Sign in as the rental company owner and retry.',
        'unauthenticated' => 'Your session expired. Sign in again and retry.',
        'object-not-found' =>
          'The selected image is no longer available on this device.',
        'canceled' => 'Image upload was canceled. Select the photos again.',
        'quota-exceeded' => 'Image storage quota was exceeded.',
        'unavailable' || 'deadline-exceeded' => 'Firebase is temporarily unavailable. Check your connection and retry.',
        _ => 'Firebase could not save the vehicle (${error.code}).',
      };
    }
    return 'Vehicle details could not be saved. Try again.';
  }

  int _id = 100;
  String nextId(String prefix) => '$prefix${_id++}';

  RentalVehicle vehicle(String id) => vehicles.firstWhere((v) => v.id == id);
  RentalVehicle? maybeVehicle(String id) {
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  RentalBooking? booking(String id) {
    for (final b in bookings) {
      if (b.id == id) return b;
    }
    return null;
  }

  int get totalVehicles => vehicles.length;
  int count(RentalVehicleStatus s) =>
      vehicles.where((v) => v.status == s).length;
  Iterable<RentalBooking> get pending =>
      bookings.where((b) => b.status == RentalBookingStatus.pending);
  Iterable<RentalBooking> get active =>
      bookings.where((b) => b.status == RentalBookingStatus.active);
  Iterable<RentalBooking> get confirmed =>
      bookings.where((b) => b.status == RentalBookingStatus.confirmed);
  Iterable<RentalBooking> get upcoming =>
      bookings.where((b) => b.status == RentalBookingStatus.confirmed);
  Iterable<RentalBooking> get overdue =>
      active.where((b) => b.end.isBefore(DateTime.now()));
  Iterable<RentalBooking> get todayOperations => bookings.where((b) {
    final today = DateUtils.dateOnly(DateTime.now());
    return (b.status == RentalBookingStatus.confirmed &&
            DateUtils.isSameDay(b.start, today)) ||
        (b.status == RentalBookingStatus.active &&
            DateUtils.isSameDay(b.end, today));
  });
  int get unreadNotifications => notifications.where((n) => !n.read).length;
  int get monthlyRevenue {
    final now = DateTime.now();
    bool thisMonth(DateTime date) =>
        date.year == now.year && date.month == now.month;
    return bookings
        .where(
          (b) =>
              (b.status == RentalBookingStatus.completed && thisMonth(b.end)) ||
              (b.status == RentalBookingStatus.active && thisMonth(b.start)),
        )
        .fold(
          0,
          (sum, b) =>
              sum + vehicle(b.vehicleId).dailyRate * b.days + b.extraCharges,
        );
  }

  int get monthlyBookings {
    final now = DateTime.now();
    return bookings
        .where((b) => b.start.year == now.year && b.start.month == now.month)
        .length;
  }

  int get completedRentals =>
      bookings.where((b) => b.status == RentalBookingStatus.completed).length;
  double get utilization => totalVehicles == 0
      ? 0
      : (count(RentalVehicleStatus.rented) +
                count(RentalVehicleStatus.reserved)) /
            totalVehicles;

  bool accept(String id) {
    final b = booking(id);
    if (b == null || b.status != RentalBookingStatus.pending) return false;
    final v = vehicle(b.vehicleId);
    if (v.status == RentalVehicleStatus.maintenance ||
        _overlaps(b, excluding: id))
      return false;
    b.status = RentalBookingStatus.confirmed;
    v.status = RentalVehicleStatus.reserved;
    notifications.insert(
      0,
      RentalNotification(
        id: nextId('n'),
        title: 'Booking confirmed',
        body: '${b.customer} · ${v.name}',
        time: DateTime.now(),
        icon: Icons.check_circle_outline,
        bookingId: b.id,
      ),
    );
    _persist((repo) async {
      await repo.updateBooking(b);
      await repo.saveVehicle(v);
      await repo.saveNotification(notifications.first);
    });
    notifyListeners();
    return true;
  }

  Future<bool> acceptPersisted(String id) async {
    final store = _management;
    if (store == null) return accept(id);
    final saved = await store.approveBooking(id);
    if (saved) {
      final b = booking(id);
      if (b != null) {
        b.status = RentalBookingStatus.awaitingPayment;
        b.paymentStatus = 'Awaiting payment';
        maybeVehicle(b.vehicleId)?.status = RentalVehicleStatus.reserved;
      }
      notifyListeners();
    }
    return saved;
  }

  Future<bool> verifyPayment(String id) async {
    final store = _management;
    if (store == null) return false;
    final saved = await store.verifyBookingPayment(id);
    if (saved) {
      final b = booking(id);
      if (b != null) {
        b.status = RentalBookingStatus.confirmed;
        b.paymentStatus = 'Paid';
      }
      notifyListeners();
    }
    return saved;
  }

  void reject(String id) {
    final b = booking(id);
    if (b == null) return;
    b.status = RentalBookingStatus.rejected;
    _refreshVehicle(b.vehicleId);
    _persist((repo) async {
      await repo.updateBooking(b);
      final v = maybeVehicle(b.vehicleId);
      if (v != null) await repo.saveVehicle(v);
    });
    notifyListeners();
  }

  void cancel(String id) {
    final b = booking(id);
    if (b == null) return;
    b.status = RentalBookingStatus.cancelled;
    _refreshVehicle(b.vehicleId);
    _persist((repo) async {
      await repo.updateBooking(b);
      final v = maybeVehicle(b.vehicleId);
      if (v != null) await repo.saveVehicle(v);
    });
    notifyListeners();
  }

  bool _overlaps(RentalBooking candidate, {String? excluding}) => bookings.any(
    (b) =>
        b.id != excluding &&
        b.vehicleId == candidate.vehicleId &&
        (b.status == RentalBookingStatus.awaitingPayment ||
            b.status == RentalBookingStatus.confirmed ||
            b.status == RentalBookingStatus.active) &&
        candidate.start.isBefore(b.end) &&
        b.start.isBefore(candidate.end),
  );

  bool canScheduleRental(String vehicleId, DateTime start, DateTime end) {
    final v = maybeVehicle(vehicleId);
    if (v == null || !end.isAfter(start)) return false;
    if (v.status == RentalVehicleStatus.maintenance) return false;
    final bookingConflict = bookings.any(
      (booking) =>
          booking.vehicleId == vehicleId &&
          (booking.status == RentalBookingStatus.awaitingPayment ||
              booking.status == RentalBookingStatus.confirmed ||
              booking.status == RentalBookingStatus.active) &&
          start.isBefore(booking.end) &&
          booking.start.isBefore(end),
    );
    if (bookingConflict) return false;
    final startDay = DateUtils.dateOnly(start);
    final endDay = DateUtils.dateOnly(end);
    final maintenanceConflict = maintenance.any((record) {
      if (record.vehicleId != vehicleId || record.status == 'Completed') {
        return false;
      }
      final serviceDay = DateUtils.dateOnly(record.date);
      return !serviceDay.isBefore(startDay) && !serviceDay.isAfter(endDay);
    });
    return !maintenanceConflict;
  }

  RentalBooking? registerWalkIn({
    required String customer,
    required String phone,
    required String email,
    required String vehicleId,
    required String pickup,
    required String dropoff,
    required DateTime start,
    required DateTime end,
    required bool withDriver,
    required String paymentMethod,
    required bool advanceReceived,
    String paymentReference = '',
  }) {
    final cleanName = customer.trim();
    if (cleanName.isEmpty ||
        phone.trim().isEmpty ||
        !advanceReceived ||
        !canScheduleRental(vehicleId, start, end)) {
      return null;
    }
    if (paymentMethod == 'Online' && paymentReference.trim().isEmpty) {
      return null;
    }
    final booking = RentalBooking(
      id: nextId('WI-'),
      customer: cleanName,
      phone: phone.trim(),
      email: email.trim(),
      vehicleId: vehicleId,
      pickup: pickup.trim(),
      dropoff: dropoff.trim(),
      start: start,
      end: end,
      status: RentalBookingStatus.confirmed,
      paymentStatus: 'Advance received',
      paymentMethod: paymentMethod,
      paymentReference: paymentReference.trim(),
      withDriver: withDriver,
      source: RentalBookingSource.walkIn,
    );
    bookings.insert(0, booking);
    final vehicle = this.vehicle(vehicleId);
    if (vehicle.status == RentalVehicleStatus.available) {
      vehicle.status = RentalVehicleStatus.reserved;
    }
    notifications.insert(
      0,
      RentalNotification(
        id: nextId('n'),
        title: 'Walk-in rental registered',
        body: '$cleanName · ${vehicle.name}',
        time: DateTime.now(),
        icon: Icons.assignment_ind_outlined,
        bookingId: booking.id,
      ),
    );
    _persist((repo) async {
      await repo.saveBooking(booking);
      await repo.saveVehicle(vehicle);
      await repo.saveNotification(notifications.first);
    });
    notifyListeners();
    return booking;
  }

  void _refreshVehicle(String id) {
    final v = maybeVehicle(id);
    if (v == null || v.status == RentalVehicleStatus.rented) return;
    if (maintenance.any(
      (record) => record.vehicleId == id && record.status != 'Completed',
    )) {
      v.status = RentalVehicleStatus.maintenance;
    } else {
      v.status =
          bookings.any(
            (b) =>
                b.vehicleId == id &&
                (b.status == RentalBookingStatus.confirmed ||
                    b.status == RentalBookingStatus.awaitingPayment),
          )
          ? RentalVehicleStatus.reserved
          : RentalVehicleStatus.available;
    }
  }

  bool confirmHandover(String id, VehicleInspection inspection) {
    final b = booking(id);
    if (b == null || b.status != RentalBookingStatus.confirmed) return false;
    handovers[id] = inspection;
    b.startOdometer = inspection.odometer;
    b.handoverNotes = inspection.notes;
    b.status = RentalBookingStatus.active;
    vehicle(b.vehicleId).status = RentalVehicleStatus.rented;
    _persist((repo) async {
      await repo.updateBooking(b);
      await repo.saveVehicle(vehicle(b.vehicleId));
      await repo.saveInspection(inspection, handover: true);
    });
    notifyListeners();
    return true;
  }

  bool completeReturn(String id, VehicleInspection inspection) {
    final b = booking(id);
    if (b == null || b.status != RentalBookingStatus.active) return false;
    returns[id] = inspection;
    b.endOdometer = inspection.odometer;
    b.returnNotes = inspection.notes;
    final initial = handovers[id];
    final damage =
        inspection.damage.trim().isNotEmpty &&
        inspection.damage.toLowerCase() != 'none' &&
        (initial == null || initial.damage != inspection.damage);
    final late = DateTime.now().isAfter(b.end);
    final missingAccessories = initial == null
        ? 0
        : initial.accessories
              .where((item) => !inspection.accessories.contains(item))
              .length;
    final lowFuel =
        initial != null && initial.fuelPercent - inspection.fuelPercent >= 20;
    b.extraCharges +=
        (late ? 5000 : 0) +
        (damage ? 10000 : 0) +
        (lowFuel ? 3000 : 0) +
        missingAccessories * 2500;
    b.status = RentalBookingStatus.completed;
    final v = vehicle(b.vehicleId);
    v.odometer = inspection.odometer;
    v.status =
        maintenance.any((m) => m.vehicleId == v.id && m.status != 'Completed')
        ? RentalVehicleStatus.maintenance
        : bookings.any(
            (other) =>
                other.vehicleId == v.id &&
                (other.status == RentalBookingStatus.confirmed ||
                    other.status == RentalBookingStatus.awaitingPayment),
          )
        ? RentalVehicleStatus.reserved
        : RentalVehicleStatus.available;
    notifications.insert(
      0,
      RentalNotification(
        id: nextId('n'),
        title: 'Vehicle returned',
        body: '${v.name} has been checked in.',
        time: DateTime.now(),
        icon: Icons.assignment_turned_in_outlined,
        bookingId: id,
        vehicleId: v.id,
      ),
    );
    _persist((repo) async {
      await repo.updateBooking(b);
      await repo.saveVehicle(v);
      await repo.saveInspection(inspection, handover: false);
      await repo.saveNotification(notifications.first);
    });
    notifyListeners();
    return true;
  }

  bool addMaintenance(MaintenanceRecord record) {
    final day = DateUtils.dateOnly(record.date);
    final conflict = bookings.any((booking) {
      if (booking.vehicleId != record.vehicleId ||
          (booking.status != RentalBookingStatus.awaitingPayment &&
              booking.status != RentalBookingStatus.confirmed &&
              booking.status != RentalBookingStatus.active)) {
        return false;
      }
      final start = DateUtils.dateOnly(booking.start);
      final end = DateUtils.dateOnly(booking.end);
      return !day.isBefore(start) && day.isBefore(end);
    });
    if (conflict) return false;
    maintenance.add(record);
    vehicle(record.vehicleId).status = RentalVehicleStatus.maintenance;
    _persist((repo) async {
      await repo.saveMaintenance(record);
      await repo.saveVehicle(vehicle(record.vehicleId));
    });
    notifyListeners();
    return true;
  }

  void completeMaintenance(String id) {
    final i = maintenance.indexWhere((m) => m.id == id);
    if (i < 0) return;
    maintenance[i].status = 'Completed';
    final v = vehicle(maintenance[i].vehicleId);
    v.lastServiceOdometer = maintenance[i].odometer;
    if (!maintenance.any((m) => m.vehicleId == v.id && m.status != 'Completed'))
      _refreshVehicle(v.id);
    _persist((repo) async {
      await repo.saveMaintenance(maintenance[i]);
      await repo.saveVehicle(v);
    });
    notifyListeners();
  }

  String newVehicleId() => _management?.newVehicleId() ?? nextId('v');

  Future<void> saveVehicle(RentalVehicle v) {
    final management = _management;
    final save = _persistenceQueue.then((_) async {
      final existing = maybeVehicle(v.id);
      final hasReservation = bookings.any(
        (b) =>
            b.vehicleId == v.id &&
            (b.status == RentalBookingStatus.awaitingPayment ||
                b.status == RentalBookingStatus.confirmed ||
                b.status == RentalBookingStatus.active),
      );
      if (existing != null &&
          hasReservation &&
          v.status != RentalVehicleStatus.rented &&
          v.status != RentalVehicleStatus.reserved) {
        v.status = existing.status;
      }
      final saved = management == null ? v : await management.saveVehicle(v);
      final index = vehicles.indexWhere((item) => item.id == saved.id);
      if (index < 0) {
        vehicles.add(saved);
      } else {
        vehicles[index] = saved;
      }
      company.fleetSize = vehicles.length;
      notifyListeners();
    });
    _persistenceQueue = save.catchError((Object error, StackTrace stack) {
      debugPrint('Vehicle save failed: $error');
    });
    return save;
  }

  void setVehicleStatus(String id, RentalVehicleStatus status) {
    final v = maybeVehicle(id);
    if (v == null) return;
    if (status == RentalVehicleStatus.available &&
        bookings.any(
          (b) =>
              b.vehicleId == id &&
              (b.status == RentalBookingStatus.awaitingPayment ||
                  b.status == RentalBookingStatus.confirmed ||
                  b.status == RentalBookingStatus.active),
        )) {
      return;
    }
    v.status = status;
    _persist((repo) => repo.saveVehicle(v));
    notifyListeners();
  }

  void updateCompany({
    required String name,
    required String phone,
    required String email,
    required String address,
    required String description,
    required String hours,
  }) {
    company.name = name;
    company.phone = phone;
    company.email = email;
    company.address = address;
    company.description = description;
    company.workingHours = hours;
    _persist((repo) => repo.saveCompanyProfile(company));
    notifyListeners();
  }

  void updateOwnerAccount({
    required String name,
    required String email,
    required String phone,
  }) {
    company.ownerName = name.trim();
    company.ownerEmail = email.trim();
    company.ownerPhone = phone.trim();
    _persist((repo) => repo.saveCompanyProfile(company));
    notifyListeners();
  }

  void saveWalkInPaymentDetails(String account, String? qr) {
    company.walkInAccount = account.trim();
    company.walkInBankQr = qr;
    _persist((repo) async {
      company.walkInBankQr = await repo.saveWalkInPaymentDetails(
        account.trim(),
        qr,
      );
      notifyListeners();
    });
    notifyListeners();
  }

  void registerCompany({
    required String ownerName,
    required String ownerEmail,
    required String ownerPhone,
    required String name,
    required String phone,
    required String email,
    required String address,
    required String description,
    required List<String> operatingLocations,
    required int fleetSize,
    required String coverImage,
  }) {
    company.ownerName = ownerName;
    company.ownerEmail = ownerEmail;
    company.ownerPhone = ownerPhone;
    company.name = name;
    company.phone = phone;
    company.email = email;
    company.address = address;
    company.location = operatingLocations.join(' · ');
    company.description = description;
    company.operatingLocations = operatingLocations;
    company.fleetSize = fleetSize;
    company.coverImage = coverImage;
    company.verified = false;
    notifyListeners();
  }

  String newCampaignId() => _management?.newCampaignId() ?? nextId('c');

  Future<void> saveCampaign(RentalCampaign campaign) {
    final management = _management;
    final save = _persistenceQueue.then((_) async {
      if (management != null) await management.saveCampaign(campaign);
      final index = campaigns.indexWhere((item) => item.id == campaign.id);
      if (index < 0) {
        campaigns.add(campaign);
      } else {
        campaigns[index] = campaign;
      }
      notifyListeners();
    });
    _persistenceQueue = save.catchError((Object error) {
      debugPrint('Campaign save failed: $error');
    });
    return save;
  }

  void toggleCampaign(String id) {
    for (final c in campaigns) {
      if (c.id == id) {
        c.active = !c.active;
        _persist((repo) => repo.saveCampaign(c));
        notifyListeners();
        return;
      }
    }
  }

  void removeCampaign(String id) {
    campaigns.removeWhere((c) => c.id == id);
    _persist((repo) => repo.deleteCampaign(id));
    notifyListeners();
  }

  void markRead(String id) {
    final n = notifications.firstWhere((x) => x.id == id);
    n.read = true;
    _persist((repo) => repo.markNotificationRead(id));
    notifyListeners();
  }

  void markAllRead() {
    for (final n in notifications) {
      n.read = true;
      _persist((repo) => repo.markNotificationRead(n.id));
    }
    notifyListeners();
  }
}
