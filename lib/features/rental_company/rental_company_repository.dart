import 'package:flutter/material.dart';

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
      ),
      RentalNotification(
        id: 'n2',
        title: 'Return due tomorrow',
        body: 'Omar Siddiqui is due to return the Land Cruiser.',
        time: now.subtract(const Duration(hours: 2)),
        icon: Icons.key_outlined,
      ),
      RentalNotification(
        id: 'n3',
        title: 'Service reminder',
        body: 'Toyota Land Cruiser is approaching its service interval.',
        time: now.subtract(const Duration(days: 1)),
        icon: Icons.build_outlined,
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
  double get rating => company.rating;
  int get reviews => company.reviews;
  late final List<RentalVehicle> vehicles;
  late final List<RentalBooking> bookings;
  late final List<MaintenanceRecord> maintenance;
  late final List<RentalCampaign> campaigns;
  late final List<RentalNotification> notifications;
  final Map<String, VehicleInspection> handovers = {};
  final Map<String, VehicleInspection> returns = {};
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
      ),
    );
    notifyListeners();
    return true;
  }

  void reject(String id) {
    final b = booking(id);
    if (b == null) return;
    b.status = RentalBookingStatus.rejected;
    _refreshVehicle(b.vehicleId);
    notifyListeners();
  }

  void cancel(String id) {
    final b = booking(id);
    if (b == null) return;
    b.status = RentalBookingStatus.cancelled;
    _refreshVehicle(b.vehicleId);
    notifyListeners();
  }

  bool _overlaps(RentalBooking candidate, {String? excluding}) => bookings.any(
    (b) =>
        b.id != excluding &&
        b.vehicleId == candidate.vehicleId &&
        (b.status == RentalBookingStatus.confirmed ||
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
          (booking.status == RentalBookingStatus.confirmed ||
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
      ),
    );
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
                b.vehicleId == id && b.status == RentalBookingStatus.confirmed,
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
                other.status == RentalBookingStatus.confirmed,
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
      ),
    );
    notifyListeners();
    return true;
  }

  bool addMaintenance(MaintenanceRecord record) {
    final day = DateUtils.dateOnly(record.date);
    final conflict = bookings.any((booking) {
      if (booking.vehicleId != record.vehicleId ||
          (booking.status != RentalBookingStatus.confirmed &&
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
    notifyListeners();
  }

  void addVehicle(RentalVehicle v) {
    vehicles.add(v);
    notifyListeners();
  }

  void updateVehicle(RentalVehicle v) {
    final i = vehicles.indexWhere((x) => x.id == v.id);
    if (i >= 0) {
      final hasReservation = bookings.any(
        (b) =>
            b.vehicleId == v.id &&
            (b.status == RentalBookingStatus.confirmed ||
                b.status == RentalBookingStatus.active),
      );
      if (hasReservation &&
          v.status != RentalVehicleStatus.rented &&
          v.status != RentalVehicleStatus.reserved) {
        v.status = vehicles[i].status;
      }
      vehicles[i] = v;
    }
    notifyListeners();
  }

  void setVehicleStatus(String id, RentalVehicleStatus status) {
    final v = maybeVehicle(id);
    if (v == null) return;
    if (status == RentalVehicleStatus.available &&
        bookings.any(
          (b) =>
              b.vehicleId == id &&
              (b.status == RentalBookingStatus.confirmed ||
                  b.status == RentalBookingStatus.active),
        )) {
      return;
    }
    v.status = status;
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
    notifyListeners();
  }

  void saveWalkInPaymentDetails(String account, String? qr) {
    company.walkInAccount = account.trim();
    company.walkInBankQr = qr;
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

  void addCampaign(RentalCampaign c) {
    campaigns.add(c);
    notifyListeners();
  }

  void updateCampaign(
    RentalCampaign c, {
    required String title,
    required String description,
    required int discount,
    required String image,
    required List<String> vehicleTypes,
    required DateTime start,
    required DateTime end,
    required bool active,
  }) {
    c.title = title;
    c.description = description;
    c.discount = discount;
    c.image = image;
    c.vehicleTypes = List<String>.of(vehicleTypes);
    c.start = start;
    c.end = end;
    c.active = active;
    notifyListeners();
  }

  void toggleCampaign(String id) {
    for (final c in campaigns) {
      if (c.id == id) {
        c.active = !c.active;
        notifyListeners();
        return;
      }
    }
  }

  void removeCampaign(String id) {
    campaigns.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  void markRead(String id) {
    final n = notifications.firstWhere((x) => x.id == id);
    n.read = true;
    notifyListeners();
  }

  void markAllRead() {
    for (final n in notifications) {
      n.read = true;
    }
    notifyListeners();
  }
}
