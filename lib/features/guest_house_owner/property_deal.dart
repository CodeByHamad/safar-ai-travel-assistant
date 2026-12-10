enum DealDiscount { percent, fixed }

typedef PropertyDeal = ({
  String id,
  String title,
  String description,
  String image,
  Set<String> roomIds,
  DealDiscount kind,
  int value,
  DateTime start,
  DateTime end,
  int minNights,
  int minRooms,
  int? limit,
  DateTime? stayStart,
  DateTime? stayEnd,
  String terms,
  bool published,
});

int dealSavings(PropertyDeal deal, int rate, int quantity) =>
    deal.kind == DealDiscount.percent
    ? rate * quantity * deal.value ~/ 100
    : deal.value.clamp(0, rate) * quantity;
