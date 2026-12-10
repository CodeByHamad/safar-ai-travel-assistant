enum ReceptionPermission {
  availability('View room availability'),
  bookings('View property bookings'),
  decisions('Accept or reject booking requests'),
  walkIns('Register walk-in guests'),
  scan('Scan booking QR codes'),
  checkIn('Check guests in'),
  checkOut('Check guests out'),
  property('View assigned guest house'),
  notifications('View operational notifications'),
  personalActivity('View personal activity'),
  personalProfile('Manage personal profile'),
  walkInPayment('Record authorized walk-in payments'),
  prices('Modify prices'),
  rooms('Manage room listings'),
  deals('Create deals'),
  finances('View financial analytics'),
  refunds('Issue refunds'),
  maintenance('Manage maintenance'),
  staff('Manage staff'),
  ownership('Modify property ownership'),
  policies('Change business policies');

  const ReceptionPermission(this.label);
  final String label;
  bool get receptionistAllowed => switch (this) {
    availability ||
    bookings ||
    decisions ||
    walkIns ||
    scan ||
    checkIn ||
    checkOut ||
    property ||
    notifications ||
    personalActivity ||
    personalProfile ||
    walkInPayment => true,
    _ => false,
  };
}

enum ReceptionAccess { active, disabled, removed, wrongProperty }

typedef Receptionist = ({
  String id,
  String name,
  String email,
  String phone,
  String propertyId,
  DateTime joined,
  bool enabled,
});

typedef OwnerEvent = ({
  String label,
  String actor,
  DateTime date,
  String? staffId,
});

enum OwnerAlertTopic {
  bookings('Booking updates'),
  reminders('Arrival and checkout reminders'),
  property('Maintenance and deal alerts'),
  reviews('New customer reviews');

  const OwnerAlertTopic(this.label);
  final String label;
}
