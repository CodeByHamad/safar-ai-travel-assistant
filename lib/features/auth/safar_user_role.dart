enum SafarUserRole {
  traveler('traveler'),
  guestHouse('guestHouse'),
  carRental('carRental'),
  travelAgency('travelAgency');

  const SafarUserRole(this.value);
  final String value;

  static SafarUserRole? fromValue(Object? value) {
    for (final role in values) {
      if (role.value == value) return role;
    }
    return null;
  }

  bool get isBusiness => this != SafarUserRole.traveler;
}
