import 'package:flutter/material.dart';

enum RentalVehicleStatus { available, reserved, rented, maintenance }

extension RentalVehicleStatusLabel on RentalVehicleStatus {
  String get label => switch (this) {
    RentalVehicleStatus.available => 'Available',
    RentalVehicleStatus.reserved => 'Reserved',
    RentalVehicleStatus.rented => 'Rented',
    RentalVehicleStatus.maintenance => 'Maintenance',
  };

  Color color(ColorScheme colors) => switch (this) {
    RentalVehicleStatus.available => const Color(0xFF1E7A52),
    RentalVehicleStatus.reserved => colors.primary,
    RentalVehicleStatus.rented => const Color(0xFF4C5E85),
    RentalVehicleStatus.maintenance => const Color(0xFFB86A12),
  };
}

enum RentalBookingStatus {
  pending,
  awaitingPayment,
  confirmed,
  active,
  completed,
  cancelled,
  rejected,
}

enum RentalBookingSource { online, walkIn }

extension RentalBookingStatusLabel on RentalBookingStatus {
  String get label => switch (this) {
    RentalBookingStatus.pending => 'Pending',
    RentalBookingStatus.awaitingPayment => 'Awaiting Payment',
    RentalBookingStatus.confirmed => 'Confirmed',
    RentalBookingStatus.active => 'Active rental',
    RentalBookingStatus.completed => 'Completed',
    RentalBookingStatus.cancelled => 'Cancelled',
    RentalBookingStatus.rejected => 'Rejected',
  };
}

class RentalVehicle {
  RentalVehicle({
    required this.id,
    required this.name,
    required this.make,
    required this.model,
    required this.year,
    required this.registration,
    required this.category,
    required this.image,
    required this.dailyRate,
    required this.seats,
    required this.transmission,
    required this.fuel,
    required this.status,
    this.deposit = 25000,
    this.ac = true,
    this.driverAvailable = true,
    this.mileage = '12 km/L',
    this.features = const ['Air conditioning', 'Bluetooth', 'GPS'],
    this.photos = const [],
    this.lastServiceOdometer = 42000,
    this.odometer = 48620,
    this.description = '',
  });
  final String id;
  String description;
  String name,
      make,
      model,
      registration,
      category,
      image,
      transmission,
      fuel,
      mileage;
  int year, dailyRate, seats, deposit, lastServiceOdometer, odometer;
  bool ac, driverAvailable;
  RentalVehicleStatus status;
  List<String> features, photos;
}

class RentalCompany {
  RentalCompany({
    required this.name,
    required this.location,
    required this.phone,
    required this.email,
    required this.address,
    required this.description,
    required this.operatingLocations,
    required this.workingHours,
    this.ownerName = '',
    this.ownerEmail = '',
    this.ownerPhone = '',
    this.coverImage = 'intro_cars',
    this.fleetSize = 0,
    this.rating = 0,
    this.reviews = 0,
    this.verified = true,
    this.walkInAccount = '',
    this.walkInBankQr,
  });
  String name, location, phone, email, address, description, workingHours;
  String ownerName, ownerEmail, ownerPhone, coverImage;
  int fleetSize;
  List<String> operatingLocations;
  double rating;
  int reviews;
  bool verified;
  String walkInAccount;
  String? walkInBankQr;
}

class RentalBooking {
  RentalBooking({
    required this.id,
    required this.customer,
    required this.phone,
    required this.email,
    required this.vehicleId,
    required this.pickup,
    required this.dropoff,
    required this.start,
    required this.end,
    required this.status,
    required this.paymentStatus,
    required this.withDriver,
    this.paymentMethod = 'Online',
    this.paymentReference = '',
    this.source = RentalBookingSource.online,
    this.startOdometer,
    this.endOdometer,
    this.handoverNotes = '',
    this.returnNotes = '',
    this.extraCharges = 0,
  });
  final String id;
  String customer,
      phone,
      email,
      vehicleId,
      pickup,
      dropoff,
      paymentStatus,
      paymentMethod,
      paymentReference;
  RentalBookingSource source;
  DateTime start, end;
  RentalBookingStatus status;
  bool withDriver;
  int? startOdometer, endOdometer;
  String handoverNotes, returnNotes;
  int extraCharges;
  int get days => end.difference(start).inDays.clamp(1, 365);
}

class MaintenanceRecord {
  MaintenanceRecord({
    required this.id,
    required this.vehicleId,
    required this.title,
    required this.date,
    required this.odometer,
    required this.estimatedCost,
    required this.status,
    this.notes = '',
  });
  final String id;
  String vehicleId, title, status, notes;
  DateTime date;
  int odometer, estimatedCost;
}

class RentalCampaign {
  RentalCampaign({
    required this.id,
    required this.title,
    required this.description,
    required this.discount,
    required this.image,
    required this.start,
    required this.end,
    this.active = true,
    this.vehicleTypes = const [],
  });
  final String id;
  String title, description, image;
  int discount;
  DateTime start, end;
  bool active;
  List<String> vehicleTypes;

  bool isLiveAt(DateTime date) {
    final day = DateUtils.dateOnly(date);
    return active &&
        !day.isBefore(DateUtils.dateOnly(start)) &&
        !day.isAfter(DateUtils.dateOnly(end));
  }
}

class RentalNotification {
  RentalNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.time,
    required this.icon,
    this.read = false,
    this.bookingId,
    this.vehicleId,
    this.campaignId,
  });
  final String id;
  String title, body;
  DateTime time;
  IconData icon;
  bool read;
  final String? bookingId;
  final String? vehicleId;
  final String? campaignId;
}

class VehicleInspection {
  VehicleInspection({
    required this.bookingId,
    required this.odometer,
    required this.fuelPercent,
    required this.exterior,
    required this.interior,
    required this.damage,
    required this.accessories,
    required this.notes,
    required this.createdAt,
  });
  final String bookingId;
  int odometer, fuelPercent;
  String exterior, interior, damage, notes;
  List<String> accessories;
  DateTime createdAt;
}
