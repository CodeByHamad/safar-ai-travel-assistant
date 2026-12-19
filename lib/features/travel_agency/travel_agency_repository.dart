import 'dart:async';

import 'package:flutter/material.dart';

import 'travel_agency_firestore_repository.dart';

import 'travel_agency_models.dart';

class TravelAgencyRepository extends ChangeNotifier {
  TravelAgencyRepository() {
    final now = DateUtils.dateOnly(DateTime.now());
    packages = [
      AgencyPackage(
        id: 'pkg-hunza',
        title: 'Hunza Valley Discovery',
        destination: 'Hunza · Gilgit-Baltistan',
        description:
            'A guided valley escape with heritage stops and mountain views.',
        image: 'intro_agency',
        start: now.add(const Duration(days: 8)),
        end: now.add(const Duration(days: 12)),
        price: 48500,
        capacity: 16,
        inclusions: [
          'Local guide',
          'Guest house stay',
          'Breakfast',
          'Airport transfer',
        ],
        images: ['intro_traveler', 'hunza'],
      ),
      AgencyPackage(
        id: 'pkg-skardu',
        title: 'Skardu Lakes & Peaks',
        destination: 'Skardu · Gilgit-Baltistan',
        description:
            'Explore alpine lakes, local culture and the high mountain road.',
        image: 'intro_traveler',
        start: now.add(const Duration(days: 16)),
        end: now.add(const Duration(days: 21)),
        price: 62500,
        capacity: 12,
        inclusions: ['Tour leader', 'Transport', 'Hotel stay', 'Breakfast'],
        images: ['intro_plan', 'intro_discover'],
      ),
      AgencyPackage(
        id: 'pkg-fairy',
        title: 'Fairy Meadows Trek',
        destination: 'Raikot · Diamer',
        description: 'A small group trek with local support and a night beneath Nanga Parbat.',
        image: 'intro_plan',
        start: now.add(const Duration(days: 24)),
        end: now.add(const Duration(days: 28)),
        price: 72000,
        capacity: 10,
        inclusions: ['Trek guide', 'Camp stay', 'Meals', 'Safety briefing'],
        status: AgencyPackageStatus.draft,
      ),
    ];
    bookings = [
      AgencyBooking(
        id: 'TA-24081',
        packageId: 'pkg-hunza',
        customer: 'Ayesha Khan',
        phone: '+92 300 1234567',
        email: 'ayesha@example.com',
        travelers: 2,
        amount: 97000,
        paymentStatus: 'Advance received',
        status: AgencyBookingStatus.pending,
        bookedAt: DateTime.now().subtract(const Duration(hours: 3)),
        source: AgencyBookingSource.online,
      ),
      AgencyBooking(
        id: 'TA-24076',
        packageId: 'pkg-skardu',
        customer: 'Hamza Ali',
        phone: '+92 321 9876543',
        email: 'hamza@example.com',
        travelers: 2,
        amount: 125000,
        paymentStatus: 'Paid',
        status: AgencyBookingStatus.confirmed,
        bookedAt: DateTime.now().subtract(const Duration(days: 1)),
        source: AgencyBookingSource.online,
      ),
      AgencyBooking(
        id: 'TA-24062',
        packageId: 'pkg-hunza',
        customer: 'Sara Noor',
        phone: '+92 312 7002221',
        email: 'sara@example.com',
        travelers: 3,
        amount: 145500,
        paymentStatus: 'Paid',
        status: AgencyBookingStatus.completed,
        bookedAt: DateTime.now().subtract(const Duration(days: 12)),
        source: AgencyBookingSource.online,
      ),
    ];
    notifications = [
      AgencyNotification(
        title: 'New tour request',
        message: 'Ayesha Khan requested Hunza Valley Discovery.',
        time: DateTime.now().subtract(const Duration(hours: 3)),
        icon: Icons.event_available_outlined,
        bookingId: 'TA-24081',
        packageId: 'pkg-hunza',
      ),
      AgencyNotification(
        title: 'Upcoming departure',
        message: 'Skardu Lakes & Peaks departs in 16 days.',
        time: DateTime.now().subtract(const Duration(hours: 8)),
        icon: Icons.luggage_outlined,
        packageId: 'pkg-skardu',
      ),
    ];
    deals = [
      AgencyDeal(
        id: 'deal-hunza',
        title: 'Hunza Early Bird',
        description: 'Save on an early booking for a Hunza Valley escape.',
        image: 'intro_agency',
        packageIds: {'pkg-hunza'},
        discountType: AgencyDealDiscount.percent,
        discountValue: 10,
        start: now.subtract(const Duration(days: 2)),
        end: now.add(const Duration(days: 24)),
        minimumTravelers: 2,
        terms: 'Subject to seat availability. Cannot be combined with another offer.',
        redemptionLimit: 20,
        published: true,
      ),
      AgencyDeal(
        id: 'deal-northern',
        title: 'Northern Routes Offer',
        description: 'A fixed saving for groups exploring the north.',
        image: 'intro_traveler',
        packageIds: {'pkg-hunza', 'pkg-skardu'},
        discountType: AgencyDealDiscount.fixed,
        discountValue: 5000,
        start: now.add(const Duration(days: 3)),
        end: now.add(const Duration(days: 40)),
        minimumTravelers: 3,
        terms: 'Discount applies per traveler on selected packages.',
        published: true,
      ),
    ];
  }

  final profile = AgencyProfile(
    name: 'Karakoram Journeys',
    address: 'Airport Road, Gilgit, Pakistan',
    phone: '+92 5811 555 019',
    email: 'hello@karakoramjourneys.pk',
    description:
        'Local guides and thoughtful journeys across Northern Pakistan.',
    operatingAreas: ['Hunza', 'Skardu', 'Gilgit', 'Fairy Meadows'],
    ownerName: 'Nadia Karim',
    ownerPhone: '+92 300 222 1870',
    ownerEmail: 'nadia@karakoramjourneys.pk',
  );

  late final List<AgencyPackage> packages;
  late final List<AgencyBooking> bookings;
  late final List<AgencyNotification> notifications;
  late final List<AgencyDeal> deals;
  TravelAgencyFirestoreRepository? _store;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Map<String, dynamic> preferences = {};
  String? lastError;
  String? get ownerUid => _store?.ownerUid;
  int seatsReserved(String packageId) => _store != null
      ? (package(packageId)?.reservedSeats ?? 0)
      : bookings
            .where(
              (b) =>
                  b.packageId == packageId &&
                  (b.seatsHeld || b.status == AgencyBookingStatus.confirmed),
            )
            .fold(0, (sum, b) => sum + b.travelers);
  Future<void> attach(TravelAgencyFirestoreRepository store) async {
    await detach();
    _store = store;
    lastError = null;
    profile.walkInAccount = '';
    profile.walkInBankQr = null;
    packages.clear();
    bookings.clear();
    deals.clear();
    notifications.clear();
    preferences.clear();
    notifyListeners();
    void failure(Object e) {
      lastError = e.toString();
      notifyListeners();
    }

    _subscriptions.add(
      store.watchPackages().listen((items) {
        packages
          ..clear()
          ..addAll(items);
        notifyListeners();
      }, onError: failure),
    );
    _subscriptions.add(
      store.watchBookings().listen((items) {
        final old = {for (final b in bookings) b.id: b.status};
        bookings
          ..clear()
          ..addAll(items);
        notifyListeners();
        for (final b in items) {
          if (old[b.id] != b.status) {
            unawaited(store.notifyBooking(b).catchError(failure));
          }
        }
      }, onError: failure),
    );
    _subscriptions.add(
      store.watchDeals().listen((items) {
        deals
          ..clear()
          ..addAll(items);
        notifyListeners();
      }, onError: failure),
    );
    _subscriptions.add(
      store.watchNotifications().listen((items) {
        notifications
          ..clear()
          ..addAll(items);
        notifyListeners();
      }, onError: failure),
    );
    final settings =
        (await store.collection('agencySettings').doc('company').get()).data();
    if (settings != null) {
      preferences.addAll(settings);
      profile.walkInAccount = settings['walkInAccount'] as String? ?? '';
      profile.walkInBankQr = settings['walkInBankQr'] as String?;
      profile.name = settings['name'] as String? ?? profile.name;
      profile.address = settings['address'] as String? ?? profile.address;
      profile.phone = settings['phone'] as String? ?? profile.phone;
      profile.email = settings['email'] as String? ?? profile.email;
      profile.description =
          settings['description'] as String? ?? profile.description;
      profile.ownerName = settings['ownerName'] as String? ?? profile.ownerName;
      profile.ownerPhone =
          settings['ownerPhone'] as String? ?? profile.ownerPhone;
      profile.ownerEmail =
          settings['ownerEmail'] as String? ?? profile.ownerEmail;
      if (settings['areas'] is List)
        profile.operatingAreas = List<String>.from(settings['areas']);
      notifyListeners();
    }
  }

  Future<void> detach() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
    _store = null;
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> savePreferences(String key, bool value) async {
    await _store?.saveSettings({key: value});
    preferences[key] = value;
    notifyListeners();
  }

  void registerAgency({
    required String ownerName,
    required String ownerEmail,
    required String ownerPhone,
    required String name,
    required String phone,
    required String email,
    required String address,
    required String description,
    required List<String> operatingAreas,
    required String coverImage,
  }) {
    profile
      ..ownerName = ownerName
      ..ownerEmail = ownerEmail
      ..ownerPhone = ownerPhone
      ..name = name
      ..phone = phone
      ..email = email
      ..address = address
      ..description = description
      ..operatingAreas = operatingAreas
      ..coverImage = coverImage
      ..verified = false;
    notifyListeners();
  }

  int get unreadNotifications =>
      notifications.where((item) => !item.read).length;

  Future<void> markNotificationRead(AgencyNotification notification) async {
    await _store?.markRead([notification]);
    if (notification.read) return;
    notification.read = true;
    notifyListeners();
  }

  Future<void> markAllNotificationsRead() async {
    await _store?.markRead(notifications);
    for (final notification in notifications) {
      notification.read = true;
    }
    notifyListeners();
  }

  int get pendingCount =>
      bookings.where((b) => b.status == AgencyBookingStatus.pending).length;
  int get confirmedCount =>
      bookings.where((b) => b.status == AgencyBookingStatus.confirmed).length;
  int get completedCount =>
      bookings.where((b) => b.status == AgencyBookingStatus.completed).length;
  int get upcomingDepartures => packages
      .where(
        (p) =>
            p.status == AgencyPackageStatus.published &&
            !DateUtils.dateOnly(p.end)
                .isBefore(DateUtils.dateOnly(DateTime.now())),
      )
      .length;
  int get monthlyBookings => bookings
      .where(
        (b) =>
            b.bookedAt.year == DateTime.now().year &&
            b.bookedAt.month == DateTime.now().month,
      )
      .length;
  int get monthlyRevenue => bookings
      .where(
        (b) =>
            b.bookedAt.year == DateTime.now().year &&
            b.bookedAt.month == DateTime.now().month &&
            b.paidAt != null &&
            (b.status == AgencyBookingStatus.confirmed ||
                b.status == AgencyBookingStatus.completed),
      )
      .fold(0, (sum, b) => sum + b.amount);

  AgencyPackage? package(String id) =>
      packages.where((p) => p.id == id).firstOrNull;
  AgencyBooking? booking(String id) =>
      bookings.where((b) => b.id == id).firstOrNull;

  Future<void> saveWalkInPaymentDetails(String account, String? qr) async {
    await _store?.saveSettings({
      'walkInAccount': account.trim(),
      'walkInBankQr': qr,
    });
    if (_store != null) {
      qr =
          (await _store!.collection('agencySettings').doc('company').get())
                  .data()?['walkInBankQr']
              as String?;
    }
    profile
      ..walkInAccount = account.trim()
      ..walkInBankQr = qr;
    notifyListeners();
  }

  AgencyDeal? deal(String id) =>
      deals.where((item) => item.id == id).firstOrNull;

  int dealRedemptions(String id) => bookings
      .where(
        (booking) =>
            booking.dealId == id &&
            booking.status != AgencyBookingStatus.cancelled,
      )
      .length;

  int dealSavings(AgencyDeal item, AgencyPackage package, int travelers) {
    final subtotal = package.price * travelers;
    final savings = item.discountType == AgencyDealDiscount.percent
        ? subtotal * item.discountValue ~/ 100
        : item.discountValue * travelers;
    return savings.clamp(0, subtotal);
  }

  bool isDealEligible(
    AgencyDeal item,
    AgencyPackage package,
    int travelers, {
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    return item.statusAt(now) == AgencyDealStatus.active &&
        (item.packageIds.isEmpty || item.packageIds.contains(package.id)) &&
        travelers >= item.minimumTravelers &&
        (item.redemptionLimit == null ||
            dealRedemptions(item.id) < item.redemptionLimit!) &&
        package.status == AgencyPackageStatus.published &&
        !DateUtils.dateOnly(package.end).isBefore(DateUtils.dateOnly(now));
  }

  List<AgencyDeal> eligibleDeals(AgencyPackage package, int travelers) =>
      deals.where((item) => isDealEligible(item, package, travelers)).toList();

  Future<void> saveDeal(AgencyDeal deal) async {
    if (_store != null) deal = await _store!.saveDeal(deal);
    final index = deals.indexWhere((item) => item.id == deal.id);
    if (index < 0) {
      deals.insert(0, deal);
    } else {
      deals[index] = deal;
    }
    notifyListeners();
  }

  Future<bool> endDeal(String id) async {
    final item = deal(id);
    if (item == null ||
        item.statusAt(DateTime.now()) != AgencyDealStatus.active) {
      return false;
    }
    await _store?.endDeal(id);
    item.ended = true;
    notifyListeners();
    return true;
  }

  Future<void> savePackage(AgencyPackage package) async {
    if (_store != null) package = await _store!.savePackage(package);
    final index = packages.indexWhere((item) => item.id == package.id);
    if (index < 0) {
      packages.insert(0, package);
    } else {
      packages[index] = package;
    }
    notifyListeners();
  }

  Future<void> updatePackageStatus(
    String id,
    AgencyPackageStatus status,
  ) async {
    await _store?.packageStatus(id, status);
    final item = package(id);
    if (item == null) return;
    item.status = status;
    notifyListeners();
  }

  Future<void> removePackage(String id) async {
    await _store?.removePackage(id);
    if (_store != null) return;
    if (bookings.any(
      (booking) =>
          booking.packageId == id &&
          booking.status != AgencyBookingStatus.cancelled,
    ))
      return;
    packages.removeWhere((item) => item.id == id);
    notifyListeners();
  }

  Future<bool> confirm(String id) async {
    if (_store != null) {
      final b = booking(id);
      await _store!.updateBooking(
        id,
        b?.status == AgencyBookingStatus.awaitingPayment
            ? AgencyBookingStatus.confirmed
            : AgencyBookingStatus.awaitingPayment,
      );
      return true;
    }
    final item = booking(id);
    if (item == null || item.status != AgencyBookingStatus.pending)
      return false;
    item.status = AgencyBookingStatus.confirmed;
    notifications.insert(
      0,
      AgencyNotification(
        title: 'Trip booking confirmed',
        message: '${item.customer} · ${item.id}',
        time: DateTime.now(),
        icon: Icons.check_circle_outline,
        bookingId: item.id,
        packageId: item.packageId,
      ),
    );
    notifyListeners();
    return true;
  }

  Future<void> updateBookingStatus(
    String id,
    AgencyBookingStatus status,
  ) async {
    if (_store != null) {
      await _store!.updateBooking(id, status);
      return;
    }
    final item = booking(id);
    if (item == null) return;
    item.status = status;
    notifyListeners();
  }

  Future<AgencyBooking?> registerWalkIn({
    required String packageId,
    required String customer,
    required String phone,
    required String email,
    required int travelers,
    required String paymentMethod,
    required String paymentReference,
    required bool advanceReceived,
    String? dealId,
    String? bookingId,
  }) async {
    final selectedPackage = package(packageId);
    if (selectedPackage == null ||
        !advanceReceived ||
        travelers < 1 ||
        customer.trim().isEmpty ||
        phone.trim().isEmpty)
      return null;
    if (paymentMethod == 'Online' && paymentReference.trim().isEmpty) {
      return null;
    }
    final confirmedSeats = bookings
        .where(
          (item) =>
              item.packageId == packageId &&
              item.status == AgencyBookingStatus.confirmed,
        )
        .fold(0, (sum, item) => sum + item.travelers);
    if ((_store == null ? confirmedSeats : selectedPackage.reservedSeats) +
            travelers >
        selectedPackage.capacity)
      return null;
    final selectedDeal = dealId == null ? null : deal(dealId);
    if (dealId != null &&
        (selectedDeal == null ||
            !isDealEligible(selectedDeal, selectedPackage, travelers))) {
      return null;
    }
    final discount = selectedDeal == null
        ? 0
        : dealSavings(selectedDeal, selectedPackage, travelers);
    final created = AgencyBooking(
      id: bookingId ?? 'TA-${DateTime.now().microsecondsSinceEpoch}',
      packageId: packageId,
      customer: customer.trim(),
      phone: phone.trim(),
      email: email.trim(),
      travelers: travelers,
      amount: selectedPackage.price * travelers - discount,
      paymentStatus: 'Advance received',
      status: AgencyBookingStatus.confirmed,
      bookedAt: DateTime.now(),
      dealId: selectedDeal?.id,
      discountAmount: discount,
      source: AgencyBookingSource.walkIn,
      paidAt: DateTime.now(),
      packageSnapshot: AgencyPackage(
        id: selectedPackage.id,
        title: selectedPackage.title,
        destination: selectedPackage.destination,
        description: selectedPackage.description,
        image: selectedPackage.image,
        start: selectedPackage.start,
        end: selectedPackage.end,
        price: selectedPackage.price,
        capacity: selectedPackage.capacity,
        inclusions: List.of(selectedPackage.inclusions),
      ),
      seatsHeld: true,
      paymentMethod: paymentMethod,
      paymentReference: paymentReference.trim(),
    );
    await _store?.saveWalkIn(created);
    if (!bookings.any((b) => b.id == created.id)) bookings.insert(0, created);
    final createdBooking = created;
    notifications.insert(
      0,
      AgencyNotification(
        title: 'Walk-in trip registered',
        message: '${customer.trim()} · ${selectedPackage.title}',
        time: DateTime.now(),
        icon: Icons.assignment_ind_outlined,
        bookingId: createdBooking.id,
        packageId: selectedPackage.id,
      ),
    );
    notifyListeners();
    return createdBooking;
  }

  Future<void> updateProfile({
    required String name,
    required String address,
    required String phone,
    required String email,
    required String description,
    required List<String> areas,
  }) async {
    await _store?.saveSettings({
      'name': name.trim(),
      'address': address.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'description': description.trim(),
      'areas': areas,
    });
    profile.name = name.trim();
    profile.address = address.trim();
    profile.phone = phone.trim();
    profile.email = email.trim();
    profile.description = description.trim();
    profile.operatingAreas = areas;
    notifyListeners();
  }

  Future<void> updateOwnerDetails({
    required String name,
    required String phone,
    required String email,
  }) async {
    await _store?.saveSettings({
      'ownerName': name.trim(),
      'ownerPhone': phone.trim(),
      'ownerEmail': email.trim(),
    });
    profile
      ..ownerName = name.trim()
      ..ownerPhone = phone.trim()
      ..ownerEmail = email.trim();
    notifyListeners();
  }
}
