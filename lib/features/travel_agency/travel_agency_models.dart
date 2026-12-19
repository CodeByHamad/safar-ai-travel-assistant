import 'package:flutter/material.dart';

enum AgencyPackageStatus { published, draft, archived }

enum AgencyBookingSource { online, walkIn }

extension AgencyPackageStatusLabel on AgencyPackageStatus {
  String get label => switch (this) {
    AgencyPackageStatus.published => 'Published',
    AgencyPackageStatus.draft => 'Draft',
    AgencyPackageStatus.archived => 'Archived',
  };
}

enum AgencyBookingStatus {
  pending,
  awaitingPayment,
  confirmed,
  completed,
  cancelled,
}

enum AgencyDealDiscount { percent, fixed }

enum AgencyDealStatus { draft, scheduled, active, expired, ended }

extension AgencyBookingStatusLabel on AgencyBookingStatus {
  String get label => switch (this) {
    AgencyBookingStatus.pending => 'Pending',
    AgencyBookingStatus.awaitingPayment => 'Awaiting Payment',
    AgencyBookingStatus.confirmed => 'Confirmed',
    AgencyBookingStatus.completed => 'Completed',
    AgencyBookingStatus.cancelled => 'Cancelled',
  };
}

class AgencyProfile {
  AgencyProfile({
    required this.name,
    required this.address,
    required this.phone,
    required this.email,
    required this.description,
    required this.operatingAreas,
    required this.ownerName,
    required this.ownerPhone,
    required this.ownerEmail,
    this.coverImage = 'intro_agency',
    this.verified = true,
    this.walkInAccount = '',
    this.walkInBankQr,
  });

  String name, address, phone, email, description, ownerName, ownerPhone;
  String ownerEmail, coverImage;
  List<String> operatingAreas;
  bool verified;
  String walkInAccount;
  String? walkInBankQr;
}

class AgencyPackage {
  AgencyPackage({
    required this.id,
    required this.title,
    required this.destination,
    required this.description,
    required this.image,
    required this.start,
    required this.end,
    required this.price,
    required this.capacity,
    required this.inclusions,
    this.images = const [],
    this.status = AgencyPackageStatus.published,
    this.reservedSeats = 0,
  });

  final String id;
  String title, destination, description, image;
  DateTime start, end;
  int price, capacity, reservedSeats;
  List<String> inclusions;
  List<String> images;
  AgencyPackageStatus status;
  int get durationDays => end.difference(start).inDays.clamp(1, 365);
}

class AgencyBooking {
  AgencyBooking({
    required this.id,
    required this.packageId,
    required this.customer,
    required this.phone,
    required this.email,
    required this.travelers,
    required this.amount,
    required this.paymentStatus,
    required this.status,
    required this.bookedAt,
    this.dealId,
    this.discountAmount = 0,
    this.source = AgencyBookingSource.online,
    this.paymentMethod = 'Online',
    this.paymentReference = '',
    this.travelerUid,
    this.packageSnapshot,
    this.paidAt,
    this.seatsHeld = false,
  });

  final String id;
  final String? travelerUid;
  final AgencyPackage? packageSnapshot;
  DateTime? paidAt;
  bool seatsHeld;
  String packageId, customer, phone, email, paymentStatus;
  String paymentMethod, paymentReference;
  int travelers, amount;
  AgencyBookingStatus status;
  DateTime bookedAt;
  String? dealId;
  int discountAmount;
  AgencyBookingSource source;
}

class AgencyNotification {
  AgencyNotification({
    this.id = '',
    required this.title,
    required this.message,
    required this.time,
    required this.icon,
    this.bookingId,
    this.packageId,
    this.dealId,
    this.read = false,
  });

  final String id;
  final String title, message;
  final DateTime time;
  final IconData icon;
  final String? bookingId, packageId, dealId;
  bool read;
}

class AgencyDeal {
  AgencyDeal({
    required this.id,
    required this.title,
    required this.description,
    required this.image,
    required this.packageIds,
    required this.discountType,
    required this.discountValue,
    required this.start,
    required this.end,
    required this.minimumTravelers,
    required this.terms,
    this.redemptionLimit,
    this.images = const [],
    this.published = false,
  });

  final String id;
  String title, description, image, terms;
  Set<String> packageIds;
  AgencyDealDiscount discountType;
  int discountValue, minimumTravelers;
  DateTime start, end;
  int? redemptionLimit;
  List<String> images;
  bool published, ended = false;

  AgencyDealStatus statusAt(DateTime now) {
    if (ended) return AgencyDealStatus.ended;
    if (!published) return AgencyDealStatus.draft;
    final today = DateUtils.dateOnly(now);
    if (today.isBefore(DateUtils.dateOnly(start))) {
      return AgencyDealStatus.scheduled;
    }
    if (today.isAfter(DateUtils.dateOnly(end))) {
      return AgencyDealStatus.expired;
    }
    return AgencyDealStatus.active;
  }
}
