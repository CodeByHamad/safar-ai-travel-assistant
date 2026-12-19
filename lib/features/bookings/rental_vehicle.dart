class RentalVehicle {
  const RentalVehicle({
    required this.id,
    required this.name,
    required this.image,
    required this.dailyRate,
    required this.seats,
    required this.transmission,
    required this.fuel,
    required this.selfDrive,
    this.chauffeurCharge,
    this.ownerUid,
    this.companyName = '',
    this.location = '',
    this.description = '',
    this.photos = const [],
    this.category = '',
  });

  final String id;
  final String name;
  final String image;
  final int dailyRate;
  final int seats;
  final String transmission;
  final String fuel;
  final bool selfDrive;
  final int? chauffeurCharge;
  final String? ownerUid;
  final String companyName, location, description;
  final List<String> photos;
  final String category;

  bool get hasDriver => chauffeurCharge != null;
  String get specifications => '$seats seats · $transmission · $fuel';
  String get rentalTypes => selfDrive && hasDriver
      ? 'Self-drive or with driver'
      : selfDrive
      ? 'Self-drive'
      : 'With driver';
  String get priceLabel {
    final amount = dailyRate.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return 'Rs. $amount / day';
  }
}

const rentalCompany = 'Gilgit Drive Rentals';
const demoFleet = [
  RentalVehicle(
    id: 'Gilgit-01',
    name: 'Toyota Corolla',
    image: 'car',
    dailyRate: 9000,
    seats: 5,
    transmission: 'Automatic',
    fuel: 'Petrol',
    selfDrive: true,
    chauffeurCharge: 2500,
  ),
  RentalVehicle(
    id: 'Gilgit-02',
    name: 'Toyota Corolla Cross',
    image: 'rental_cross',
    dailyRate: 11500,
    seats: 5,
    transmission: 'Automatic',
    fuel: 'Hybrid',
    selfDrive: false,
    chauffeurCharge: 3000,
  ),
  RentalVehicle(
    id: 'Gilgit-03',
    name: 'Suzuki Alto',
    image: 'rental_alto',
    dailyRate: 4500,
    seats: 4,
    transmission: 'Manual',
    fuel: 'Petrol',
    selfDrive: true,
  ),
];
