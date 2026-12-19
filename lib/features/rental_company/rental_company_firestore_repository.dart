import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../auth/firebase_image_storage.dart';
import '../auth/registration_cover_uploader.dart';
import 'rental_company_models.dart';

/// Owner scoped persistence for the Rental Company dashboard.
///
/// Fleet and operational records live below businessProfiles/{ownerUid};
/// customer bookings use the same top-level collection pattern as stayBookings
/// so the traveler and provider interfaces can share a booking document.
class RentalCompanyFirestoreRepository {
  RentalCompanyFirestoreRepository({
    required this.ownerUid,
    FirebaseFirestore? firestore,
    FirebaseImageStorage? imageStorage,
    RegistrationCoverUploader? photoUploader,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _imageStorage = imageStorage ?? FirebaseImageStorage(),
       _photoUploader = photoUploader ?? RegistrationCoverUploader();

  final String ownerUid;
  final FirebaseFirestore _firestore;
  final FirebaseImageStorage _imageStorage;
  final RegistrationCoverUploader _photoUploader;

  DocumentReference<Map<String, dynamic>> get _business =>
      _firestore.collection('businessProfiles').doc(ownerUid);

  CollectionReference<Map<String, dynamic>> _collection(String name) =>
      _business.collection(name);

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('rentalBookings');

  Future<void> _requireOwner() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid) {
      throw const RegistrationCoverException(
        'Sign in as this rental company owner to manage its records.',
      );
    }
  }

  Future<RentalCompanyData> load() async {
    await _requireOwner();
    final results = await Future.wait([
      _collection('vehicles').get(),
      _bookings.where('ownerUid', isEqualTo: ownerUid).get(),
      _collection('maintenance').get(),
      _collection('campaigns').get(),
      _collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(300)
          .get(),
      _collection('inspections').get(),
    ]);
    final settings = await _collection('settings').doc('company').get();
    final inspections = <String, VehicleInspection>{};
    for (final doc in results[5].docs) {
      final item = doc.data();
      final inspection = _inspectionFromMap(doc.id, item);
      if (item['type'] == 'handover') {
        inspections['handover:${doc.id}'] = inspection;
      } else if (item['type'] == 'return') {
        inspections['return:${doc.id}'] = inspection;
      }
    }
    return RentalCompanyData(
      vehicles: results[0].docs
          .map((doc) => _vehicleFromMap(doc.id, doc.data()))
          .toList(),
      bookings:
          results[1].docs
              .map((doc) => _bookingFromMap(doc.id, doc.data()))
              .toList()
            ..sort((a, b) => b.start.compareTo(a.start)),
      maintenance: results[2].docs
          .map((doc) => _maintenanceFromMap(doc.id, doc.data()))
          .toList(),
      campaigns: results[3].docs
          .map((doc) => _campaignFromMap(doc.id, doc.data()))
          .toList(),
      notifications: results[4].docs
          .map((doc) => _notificationFromMap(doc.id, doc.data()))
          .toList(),
      inspections: inspections,
      workingHours: settings.data()?['workingHours'] as String?,
    );
  }

  Stream<List<RentalBooking>> watchBookings() => _bookings
      .where('ownerUid', isEqualTo: ownerUid)
      .snapshots()
      .map((snapshot) {
        final values =
            snapshot.docs
                .map((doc) => _bookingFromMap(doc.id, doc.data()))
                .toList()
              ..sort((a, b) => b.start.compareTo(a.start));
        return values;
      });

  Stream<List<RentalVehicle>> watchVehicles() =>
      _collection('vehicles').snapshots().map(
        (snapshot) => snapshot.docs
            .map((doc) => _vehicleFromMap(doc.id, doc.data()))
            .toList(),
      );

  String newVehicleId() => _collection('vehicles').doc().id;

  Future<RentalVehicle> saveVehicle(RentalVehicle vehicle) async {
    await _requireOwner();
    if (vehicle.photos.length > 4) {
      throw const RegistrationCoverException(
        'Choose up to four supporting vehicle photos.',
      );
    }
    final ref = _collection('vehicles').doc(vehicle.id);
    final existing = await ref.get();
    final old = existing.data() ?? const <String, dynamic>{};
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid) {
      throw const RegistrationCoverException(
        'Sign in as the rental company owner to save this vehicle.',
      );
    }
    final photos = <String>[];
    for (var index = 0; index < vehicle.photos.length; index++) {
      photos.add(
        await _photoUploader.uploadRentalVehiclePhoto(
          user,
          vehicle.photos[index],
          vehicleId: vehicle.id,
          slot: 'supporting${index + 1}',
        ),
      );
    }
    final image = await _photoUploader.uploadRentalVehiclePhoto(
      user,
      vehicle.image,
      vehicleId: vehicle.id,
      slot: 'main',
    );
    final data = _vehicleToMap(vehicle, image: image, photos: photos);
    final profile = (await _business.get()).data() ?? {};
    await ref.set({
      ...data,
      'companyName': profile['businessName'] as String? ?? '',
      'location': profile['address'] as String? ?? '',
      'ownerUid': ownerUid,
      'createdAt': existing.exists
          ? old['createdAt']
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    final kept = {image, ...photos};
    final oldImages = <String>{
      if (old['image'] is String) old['image'] as String,
      ...((old['photos'] as List<dynamic>? ?? const []).whereType<String>()),
    };
    for (final oldImage in oldImages.difference(kept)) {
      // Legacy Storage cleanup must not mark a committed save as failed.
      try {
        await _deleteManagedImage(oldImage);
      } on Exception {
        debugPrint(
          'The vehicle was saved, but a legacy photo could not be removed.',
        );
      }
    }
    return RentalVehicle(
      id: vehicle.id,
      name: vehicle.name,
      description: vehicle.description,
      make: vehicle.make,
      model: vehicle.model,
      year: vehicle.year,
      registration: vehicle.registration,
      category: vehicle.category,
      image: image,
      dailyRate: vehicle.dailyRate,
      seats: vehicle.seats,
      transmission: vehicle.transmission,
      fuel: vehicle.fuel,
      status: vehicle.status,
      deposit: vehicle.deposit,
      ac: vehicle.ac,
      driverAvailable: vehicle.driverAvailable,
      mileage: vehicle.mileage,
      features: vehicle.features,
      photos: photos,
      lastServiceOdometer: vehicle.lastServiceOdometer,
      odometer: vehicle.odometer,
    );
  }

  Future<void> deleteVehicle(String vehicleId) async {
    await _requireOwner();
    final ref = _collection('vehicles').doc(vehicleId);
    final snapshot = await ref.get();
    final data = snapshot.data();
    await ref.delete();
    if (data == null) return;
    final photos = <String>{
      if (data['image'] is String) data['image'] as String,
      ...((data['photos'] as List<dynamic>? ?? const []).whereType<String>()),
    };
    for (final photo in photos) {
      await _deleteManagedImage(photo);
    }
  }

  Future<void> saveBooking(RentalBooking booking) async {
    await _requireOwner();
    final ref = _bookings.doc(booking.id);
    await _firestore.runTransaction((tx) async {
      final old = await tx.get(ref);
      if (old.exists) {
        if (old.data()?['ownerUid'] == ownerUid) return;
        throw StateError('Booking reference already exists.');
      }
      final vehicle = _collection('vehicles').doc(booking.vehicleId);
      final car = await tx.get(vehicle);
      if (car.data()?['status'] != 'available') {
        throw StateError('This vehicle is no longer available.');
      }
      tx.set(ref, {
        ..._bookingToMap(booking),
        'ownerUid': ownerUid,
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.update(vehicle, {
        'status': 'reserved',
        'currentBookingId': booking.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateBooking(RentalBooking booking) async {
    await _requireOwner();
    final ref = _bookings.doc(booking.id);
    await _firestore.runTransaction((tx) async {
      final old = await tx.get(ref);
      final vehicle = _collection('vehicles').doc(booking.vehicleId);
      final car = await tx.get(vehicle);
      if (old.data()?['ownerUid'] != ownerUid)
        throw StateError('Booking owner mismatch.');
      tx.update(ref, {
        ..._bookingToMap(booking),
        'ownerUid': ownerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if ([
            RentalBookingStatus.cancelled,
            RentalBookingStatus.rejected,
            RentalBookingStatus.completed,
          ].contains(booking.status) &&
          car.data()?['currentBookingId'] == booking.id) {
        tx.update(vehicle, {
          'status': 'available',
          'currentBookingId': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<bool> approveBooking(String id) async {
    await _requireOwner();
    return _firestore.runTransaction((tx) async {
      final ref = _bookings.doc(id);
      final snapshot = await tx.get(ref);
      final data = snapshot.data();
      if (data == null ||
          data['ownerUid'] != ownerUid ||
          data['status'] != 'pending')
        return false;
      final vehicle = _collection('vehicles').doc(data['vehicleId'] as String);
      final car = await tx.get(vehicle);
      if (car.data()?['status'] != 'available') return false;
      tx.update(ref, {
        'status': 'awaitingPayment',
        'paymentStatus': 'Awaiting payment',
        'acceptedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(vehicle, {
        'status': 'reserved',
        'currentBookingId': id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  Future<bool> verifyBookingPayment(String id) async {
    await _requireOwner();
    return _firestore.runTransaction((tx) async {
      final ref = _bookings.doc(id);
      final data = (await tx.get(ref)).data();
      if (data?['ownerUid'] != ownerUid || data?['status'] != 'awaitingPayment')
        return false;
      tx.update(ref, {
        'status': 'confirmed',
        'paymentStatus': 'Paid',
        'paidAt': FieldValue.serverTimestamp(),
        'paymentVerifiedBy': ownerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  Future<void> saveMaintenance(MaintenanceRecord record) async {
    await _requireOwner();
    final ref = _collection('maintenance').doc(record.id);
    final old = await ref.get();
    final oldCreatedAt = old.data()?['createdAt'];
    await ref.set({
      'ownerUid': ownerUid,
      'vehicleId': record.vehicleId,
      'title': record.title,
      'date': Timestamp.fromDate(record.date),
      'odometer': record.odometer,
      'estimatedCost': record.estimatedCost,
      'status': record.status,
      'notes': record.notes,
      'createdAt': oldCreatedAt ?? FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  String newCampaignId() => _collection('campaigns').doc().id;

  Future<void> saveCampaign(RentalCampaign campaign) async {
    await _requireOwner();
    final ref = _collection('campaigns').doc(campaign.id);
    final old = await ref.get();
    final oldCreatedAt = old.data()?['createdAt'];
    final user = FirebaseAuth.instance.currentUser!;
    final image = await _photoUploader.uploadRentalCampaignBanner(
      user,
      campaign.image,
      campaignId: campaign.id,
    );
    await ref.set({
      'ownerUid': ownerUid,
      'title': campaign.title,
      'description': campaign.description,
      'discount': campaign.discount,
      'image': image,
      'startAt': Timestamp.fromDate(campaign.start),
      'endAt': Timestamp.fromDate(campaign.end),
      'active': campaign.active,
      'vehicleTypes': campaign.vehicleTypes,
      'createdAt': oldCreatedAt ?? FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    campaign.image = image;
  }

  Future<void> saveCompanyProfile(RentalCompany company) async {
    await _requireOwner();
    await _business.update({
      'ownerName': company.ownerName,
      'ownerEmail': company.ownerEmail,
      'ownerPhone': company.ownerPhone,
      'businessName': company.name,
      'email': company.email,
      'phone': company.phone,
      'address': company.address,
      'description': company.description,
      'operatingAreas': company.operatingLocations,
      'fleetSize': company.fleetSize < 1 ? 1 : company.fleetSize,
      'coverImageRef': company.coverImage,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _collection('settings').doc('company').set({
      'ownerUid': ownerUid,
      'workingHours': company.workingHours,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<String?> saveWalkInPaymentDetails(String account, String? qr) async {
    await _requireOwner();
    final oldQr = (await _business.get()).data()?['walkInQr'] as String?;
    String? uploadedQr;
    if (qr != null && qr.trim().isNotEmpty) {
      uploadedQr = qr.startsWith('https://') || qr.startsWith('gs://')
          ? qr
          : await _imageStorage.uploadBusinessImage(
              ownerUid,
              'payment',
              qr,
              fileName:
                  'walk_in_payment_qr_${DateTime.now().microsecondsSinceEpoch}.${_extension(qr)}',
            );
    }
    await _business.update({
      'walkInAccount': account,
      'walkInQr': uploadedQr ?? FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (oldQr != null && oldQr != uploadedQr) await _deleteManagedImage(oldQr);
    return uploadedQr;
  }

  Future<Map<String, String?>> loadWalkInPaymentDetails() async {
    await _requireOwner();
    final data = (await _business.get()).data() ?? const <String, dynamic>{};
    return {
      'account': data['walkInAccount'] as String? ?? '',
      'qr': data['walkInQr'] as String?,
    };
  }

  Future<void> deleteCampaign(String id) async {
    await _requireOwner();
    final ref = _collection('campaigns').doc(id);
    final image = (await ref.get()).data()?['image'] as String?;
    await ref.delete();
    if (image != null) await _deleteManagedImage(image);
  }

  Future<void> saveNotification(RentalNotification notification) async {
    await _requireOwner();
    final ref = _collection('notifications').doc(notification.id);
    final old = await ref.get();
    if (old.exists) return;
    final oldCreatedAt = old.data()?['createdAt'];
    await ref.set({
      'ownerUid': ownerUid,
      'title': notification.title,
      'body': notification.body,
      'iconCodePoint': notification.icon.codePoint,
      'read': notification.read,
      if (notification.bookingId != null) 'bookingId': notification.bookingId,
      if (notification.vehicleId != null) 'vehicleId': notification.vehicleId,
      if (notification.campaignId != null)
        'campaignId': notification.campaignId,
      'createdAt': oldCreatedAt ?? Timestamp.fromDate(notification.time),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> markNotificationRead(String id) async {
    await _requireOwner();
    await _collection('notifications')
        .doc(id)
        .update({'read': true, 'readAt': FieldValue.serverTimestamp()});
  }

  Future<void> saveInspection(
    VehicleInspection inspection, {
    required bool handover,
  }) async {
    await _requireOwner();
    await _collection('inspections')
        .doc('${inspection.bookingId}_${handover ? 'handover' : 'return'}')
        .set({
          ..._inspectionToMap(inspection),
          'ownerUid': ownerUid,
          'type': handover ? 'handover' : 'return',
          'updatedAt': FieldValue.serverTimestamp(),
          'createdAt': Timestamp.fromDate(inspection.createdAt),
        }, SetOptions(merge: true));
  }

  Future<void> _deleteManagedImage(String path) async {
    if (path.contains('firebasestorage.googleapis.com')) {
      await _imageStorage.deleteRemoteImage(path);
    }
  }

  String _extension(String value) {
    final path = value.split('?').first.replaceAll('\\', '/');
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    final extension = dot < 0 ? 'jpg' : name.substring(dot + 1).toLowerCase();
    return {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)
        ? extension
        : 'jpg';
  }

  DateTime _date(Object? value) =>
      value is Timestamp ? value.toDate() : DateTime.now();
  RentalVehicle _vehicleFromMap(String id, Map<String, dynamic> data) =>
      RentalVehicle(
        id: id,
        name: data['name'] as String? ?? '',
        description: data['description'] as String? ?? '',
        make: data['make'] as String? ?? '',
        model: data['model'] as String? ?? '',
        year: data['year'] as int? ?? 0,
        registration: data['registration'] as String? ?? '',
        category: data['category'] as String? ?? '',
        image: data['image'] as String? ?? '',
        dailyRate: data['dailyRate'] as int? ?? 0,
        seats: data['seats'] as int? ?? 1,
        transmission: data['transmission'] as String? ?? '',
        fuel: data['fuel'] as String? ?? '',
        status: RentalVehicleStatus.values.firstWhere(
          (item) => item.name == data['status'],
          orElse: () => RentalVehicleStatus.available,
        ),
        deposit: data['deposit'] as int? ?? 0,
        ac: data['ac'] as bool? ?? false,
        driverAvailable: data['driverAvailable'] as bool? ?? false,
        mileage: data['mileage'] as String? ?? '',
        features: (data['features'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
        photos: (data['photos'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
        lastServiceOdometer: data['lastServiceOdometer'] as int? ?? 0,
        odometer: data['odometer'] as int? ?? 0,
      );

  Map<String, dynamic> _vehicleToMap(
    RentalVehicle value, {
    required String image,
    required List<String> photos,
  }) => {
    'name': value.name,
    'description': value.description,
    'make': value.make,
    'model': value.model,
    'year': value.year,
    'registration': value.registration,
    'category': value.category,
    'image': image,
    'dailyRate': value.dailyRate,
    'seats': value.seats,
    'transmission': value.transmission,
    'fuel': value.fuel,
    'status': value.status.name,
    'deposit': value.deposit,
    'ac': value.ac,
    'driverAvailable': value.driverAvailable,
    'mileage': value.mileage,
    'features': value.features,
    'photos': photos,
    'lastServiceOdometer': value.lastServiceOdometer,
    'odometer': value.odometer,
  };

  RentalBooking _bookingFromMap(String id, Map<String, dynamic> data) =>
      RentalBooking(
        id: id,
        customer: data['customer'] as String? ?? '',
        phone: data['phone'] as String? ?? '',
        email: data['email'] as String? ?? '',
        vehicleId: data['vehicleId'] as String? ?? '',
        pickup: data['pickup'] as String? ?? '',
        dropoff: data['dropoff'] as String? ?? '',
        start: _date(data['startAt']),
        end: _date(data['endAt']),
        status: RentalBookingStatus.values.firstWhere(
          (v) => v.name == data['status'],
          orElse: () => RentalBookingStatus.pending,
        ),
        paymentStatus: data['paymentStatus'] as String? ?? 'Pending',
        withDriver: data['withDriver'] as bool? ?? false,
        paymentMethod: data['paymentMethod'] as String? ?? 'Online',
        paymentReference: data['paymentReference'] as String? ?? '',
        source: data['source'] == 'walkIn'
            ? RentalBookingSource.walkIn
            : RentalBookingSource.online,
        startOdometer: data['startOdometer'] as int?,
        endOdometer: data['endOdometer'] as int?,
        handoverNotes: data['handoverNotes'] as String? ?? '',
        returnNotes: data['returnNotes'] as String? ?? '',
        extraCharges: data['extraCharges'] as int? ?? 0,
      );

  Map<String, dynamic> _bookingToMap(RentalBooking value) => {
    'bookingId': value.id,
    'customer': value.customer,
    'phone': value.phone,
    'email': value.email,
    'vehicleId': value.vehicleId,
    'pickup': value.pickup,
    'dropoff': value.dropoff,
    'startAt': Timestamp.fromDate(value.start),
    'endAt': Timestamp.fromDate(value.end),
    'status': value.status.name,
    'paymentStatus': value.paymentStatus,
    'paymentMethod': value.paymentMethod,
    'paymentReference': value.paymentReference,
    'source': value.source.name,
    'withDriver': value.withDriver,
    'startOdometer': value.startOdometer,
    'endOdometer': value.endOdometer,
    'handoverNotes': value.handoverNotes,
    'returnNotes': value.returnNotes,
    'extraCharges': value.extraCharges,
  };

  MaintenanceRecord _maintenanceFromMap(String id, Map<String, dynamic> data) =>
      MaintenanceRecord(
        id: id,
        vehicleId: data['vehicleId'] as String? ?? '',
        title: data['title'] as String? ?? '',
        date: _date(data['date']),
        odometer: data['odometer'] as int? ?? 0,
        estimatedCost: data['estimatedCost'] as int? ?? 0,
        status: data['status'] as String? ?? 'Scheduled',
        notes: data['notes'] as String? ?? '',
      );

  RentalCampaign _campaignFromMap(String id, Map<String, dynamic> data) =>
      RentalCampaign(
        id: id,
        title: data['title'] as String? ?? '',
        description: data['description'] as String? ?? '',
        discount: data['discount'] as int? ?? 0,
        image: data['image'] as String? ?? '',
        start: _date(data['startAt']),
        end: _date(data['endAt']),
        active: data['active'] as bool? ?? false,
        vehicleTypes: (data['vehicleTypes'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
      );

  RentalNotification _notificationFromMap(
    String id,
    Map<String, dynamic> data,
  ) => RentalNotification(
    id: id,
    title: data['title'] as String? ?? '',
    body: data['body'] as String? ?? '',
    time: _date(data['createdAt']),
    icon: _iconForCodePoint(
      data['iconCodePoint'] as int? ?? Icons.notifications.codePoint,
    ),
    read: data['read'] as bool? ?? false,
    bookingId: data['bookingId'] as String?,
    vehicleId: data['vehicleId'] as String?,
    campaignId: data['campaignId'] as String?,
  );

  IconData _iconForCodePoint(int codePoint) {
    if (codePoint == Icons.event_available_outlined.codePoint) {
      return Icons.event_available_outlined;
    }
    if (codePoint == Icons.check_circle_outline.codePoint) {
      return Icons.check_circle_outline;
    }
    if (codePoint == Icons.assignment_ind_outlined.codePoint) {
      return Icons.assignment_ind_outlined;
    }
    if (codePoint == Icons.assignment_turned_in_outlined.codePoint) {
      return Icons.assignment_turned_in_outlined;
    }
    if (codePoint == Icons.key_outlined.codePoint) return Icons.key_outlined;
    if (codePoint == Icons.build_outlined.codePoint)
      return Icons.build_outlined;
    return Icons.notifications_outlined;
  }

  VehicleInspection _inspectionFromMap(String id, Map<String, dynamic> data) =>
      VehicleInspection(
        bookingId: data['bookingId'] as String? ?? id,
        odometer: data['odometer'] as int? ?? 0,
        fuelPercent: data['fuelPercent'] as int? ?? 0,
        exterior: data['exterior'] as String? ?? '',
        interior: data['interior'] as String? ?? '',
        damage: data['damage'] as String? ?? '',
        accessories: (data['accessories'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
        notes: data['notes'] as String? ?? '',
        createdAt: _date(data['createdAt']),
      );

  Map<String, dynamic> _inspectionToMap(VehicleInspection value) => {
    'bookingId': value.bookingId,
    'odometer': value.odometer,
    'fuelPercent': value.fuelPercent,
    'exterior': value.exterior,
    'interior': value.interior,
    'damage': value.damage,
    'accessories': value.accessories,
    'notes': value.notes,
  };
}

class RentalCompanyData {
  const RentalCompanyData({
    required this.vehicles,
    required this.bookings,
    required this.maintenance,
    required this.campaigns,
    required this.notifications,
    required this.inspections,
    this.workingHours,
  });
  final List<RentalVehicle> vehicles;
  final List<RentalBooking> bookings;
  final List<MaintenanceRecord> maintenance;
  final List<RentalCampaign> campaigns;
  final List<RentalNotification> notifications;
  final Map<String, VehicleInspection> inspections;
  final String? workingHours;
}
