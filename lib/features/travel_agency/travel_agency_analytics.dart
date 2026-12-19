import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'travel_agency_models.dart';
import 'travel_agency_repository.dart';

enum _AgencyRange {
  today('Today'),
  week('Last 7 days'),
  month('Last 30 days'),
  currentMonth('This month'),
  custom('Custom');

  const _AgencyRange(this.label);
  final String label;
}

enum _AgencyTrend {
  revenue('Revenue'),
  bookings('Bookings'),
  travelers('Travelers');

  const _AgencyTrend(this.label);
  final String label;
}

String _analyticsMoney(num amount) =>
    'Rs ${amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';

class AgencyAnalyticsScreen extends StatefulWidget {
  const AgencyAnalyticsScreen({super.key, required this.repository});
  final TravelAgencyRepository repository;

  @override
  State<AgencyAnalyticsScreen> createState() => _AgencyAnalyticsScreenState();
}

class _AgencyAnalyticsScreenState extends State<AgencyAnalyticsScreen> {
  _AgencyRange _range = _AgencyRange.week;
  _AgencyTrend _trend = _AgencyTrend.revenue;
  DateTimeRange? _customRange;
  int? _selectedPoint;
  bool _packageRevenue = false;
  bool _dealSavings = false;

  DateTimeRange _dateRange(DateTime today) =>
      _range == _AgencyRange.custom && _customRange != null
      ? _customRange!
      : DateTimeRange(
          start: switch (_range) {
            _AgencyRange.today => today,
            _AgencyRange.week => today.subtract(const Duration(days: 6)),
            _AgencyRange.month => today.subtract(const Duration(days: 29)),
            _AgencyRange.currentMonth => DateTime(today.year, today.month),
            _AgencyRange.custom => today,
          },
          end: today,
        );

  Future<void> _selectRange(_AgencyRange range, DateTime today) async {
    if (range == _AgencyRange.custom) {
      final value = await showDateRangePicker(
        context: context,
        firstDate: DateTime(today.year - 2),
        lastDate: today,
        initialDateRange: _dateRange(today),
      );
      if (!mounted || value == null) return;
      _customRange = value;
    }
    setState(() {
      _range = range;
      _selectedPoint = null;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Business analytics')),
    body: ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final dates = MaterialLocalizations.of(context);
        final today = DateUtils.dateOnly(DateTime.now());
        final range = _dateRange(today);
        final start = DateUtils.dateOnly(range.start);
        final end = DateUtils.dateOnly(range.end);
        final periodBookings = widget.repository.bookings.where((booking) {
          final booked = DateUtils.dateOnly(booking.bookedAt);
          return !booked.isBefore(start) && !booked.isAfter(end);
        }).toList();
        final revenue = periodBookings
            .where(
              (booking) =>
                  booking.paidAt != null &&
                  (booking.status == AgencyBookingStatus.confirmed ||
                      booking.status == AgencyBookingStatus.completed),
            )
            .fold<int>(0, (sum, booking) => sum + booking.amount);
        final confirmedValue = periodBookings
            .where(
              (booking) =>
                  booking.paidAt != null &&
                  booking.status == AgencyBookingStatus.confirmed,
            )
            .fold<int>(0, (sum, booking) => sum + booking.amount);
        final completedRevenue = periodBookings
            .where(
              (booking) =>
                  booking.paidAt != null &&
                  booking.status == AgencyBookingStatus.completed,
            )
            .fold<int>(0, (sum, booking) => sum + booking.amount);
        final pendingValue = periodBookings
            .where((booking) => booking.status == AgencyBookingStatus.pending)
            .fold<int>(0, (sum, booking) => sum + booking.amount);
        final travelers = periodBookings
            .where((booking) => booking.status != AgencyBookingStatus.cancelled)
            .fold<int>(0, (sum, booking) => sum + booking.travelers);
        final cancelled = periodBookings
            .where((booking) => booking.status == AgencyBookingStatus.cancelled)
            .length;
        final cancellationRate = periodBookings.isEmpty
            ? 0.0
            : cancelled / periodBookings.length;
        final days = <DateTime>[
          for (
            var day = start;
            !day.isAfter(end);
            day = day.add(const Duration(days: 1))
          )
            day,
        ];
        if (days.isEmpty) days.add(today);
        final counts = [
          for (final day in days)
            periodBookings
                .where((booking) => DateUtils.isSameDay(booking.bookedAt, day))
                .toList(),
        ];
        final values = [
          for (final dayBookings in counts)
            switch (_trend) {
              _AgencyTrend.revenue =>
                dayBookings
                    .where(
                      (booking) =>
                          booking.paidAt != null &&
                          (booking.status == AgencyBookingStatus.confirmed ||
                              booking.status == AgencyBookingStatus.completed),
                    )
                    .fold<double>(0, (sum, booking) => sum + booking.amount),
              _AgencyTrend.bookings => dayBookings.length.toDouble(),
              _AgencyTrend.travelers =>
                dayBookings
                    .where(
                      (booking) =>
                          booking.status != AgencyBookingStatus.cancelled,
                    )
                    .fold<double>(0, (sum, booking) => sum + booking.travelers),
            },
        ];
        final selected = (_selectedPoint ?? values.length - 1).clamp(
          0,
          values.length - 1,
        );
        final double maxValue = math
            .max(1.0, values.fold<double>(0.0, math.max))
            .toDouble();
        final packageRows =
            [
              for (final package in widget.repository.packages)
                (
                  package,
                  periodBookings
                      .where((booking) => booking.packageId == package.id)
                      .toList(),
                ),
            ]..sort((a, b) {
              final aCount = a.$2.length;
              final bCount = b.$2.length;
              final aValue = a.$2.fold<int>(
                0,
                (sum, booking) =>
                    sum +
                    ((booking.paidAt != null &&
                            (booking.status == AgencyBookingStatus.confirmed ||
                                booking.status ==
                                    AgencyBookingStatus.completed))
                        ? booking.amount
                        : 0),
              );
              final bValue = b.$2.fold<int>(
                0,
                (sum, booking) =>
                    sum +
                    ((booking.paidAt != null &&
                            (booking.status == AgencyBookingStatus.confirmed ||
                                booking.status ==
                                    AgencyBookingStatus.completed))
                        ? booking.amount
                        : 0),
              );
              return _packageRevenue
                  ? bValue.compareTo(aValue)
                  : bCount.compareTo(aCount);
            });
        final dealRows =
            [
              for (final deal in widget.repository.deals)
                (
                  deal,
                  periodBookings
                      .where((booking) => booking.dealId == deal.id)
                      .toList(),
                ),
            ]..sort((a, b) {
              final aSavings = a.$2.fold<int>(
                0,
                (sum, booking) => sum + booking.discountAmount,
              );
              final bSavings = b.$2.fold<int>(
                0,
                (sum, booking) => sum + booking.discountAmount,
              );
              return _dealSavings
                  ? bSavings.compareTo(aSavings)
                  : b.$2.length.compareTo(a.$2.length);
            });
        final online = periodBookings
            .where((booking) => booking.source == AgencyBookingSource.online)
            .length;
        final walkIns = periodBookings
            .where((booking) => booking.source == AgencyBookingSource.walkIn)
            .length;
        final bookedOnlineShare = periodBookings.isEmpty
            ? 0.0
            : online / periodBookings.length;
        final dateLabel =
            '${dates.formatMediumDate(start)} – ${dates.formatMediumDate(end)}';
        final selectedLabel = switch (_trend) {
          _AgencyTrend.revenue => _analyticsMoney(values[selected]),
          _AgencyTrend.bookings => '${values[selected].round()} bookings',
          _AgencyTrend.travelers => '${values[selected].round()} travelers',
        };

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            Text(
              widget.repository.profile.name,
              style: theme.textTheme.titleMedium,
            ),
            Text(
              dateLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final rangeOption in _AgencyRange.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 7),
                      child: ChoiceChip(
                        label: Text(rangeOption.label),
                        selected: _range == rangeOption,
                        onSelected: (_) => _selectRange(rangeOption, today),
                      ),
                    ),
                ],
              ),
            ),
            Card(
              color: colors.primaryContainer,
              margin: const EdgeInsets.only(top: 12),
              child: Padding(
                padding: const EdgeInsets.all(19),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Revenue from confirmed and completed trips',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _analyticsMoney(revenue),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${periodBookings.length} booking records in this period',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth < 290
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 8) / 2;
                final metrics = <(String, String, IconData)>[
                  (
                    'Confirmed value',
                    _analyticsMoney(confirmedValue),
                    Icons.event_available_outlined,
                  ),
                  (
                    'Completed revenue',
                    _analyticsMoney(completedRevenue),
                    Icons.task_alt_outlined,
                  ),
                  (
                    'Pending value',
                    _analyticsMoney(pendingValue),
                    Icons.timelapse_outlined,
                  ),
                  ('Travelers', '$travelers', Icons.groups_outlined),
                  (
                    'Average booking',
                    _analyticsMoney(
                      periodBookings.isEmpty
                          ? 0
                          : periodBookings.fold<int>(
                                  0,
                                  (sum, b) => sum + b.amount,
                                ) /
                                periodBookings.length,
                    ),
                    Icons.receipt_long_outlined,
                  ),
                  (
                    'Cancellation rate',
                    '${(cancellationRate * 100).toStringAsFixed(1)}%',
                    Icons.event_busy_outlined,
                  ),
                ];
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, value, icon) in metrics)
                      SizedBox(
                        width: width,
                        child: Card.outlined(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(icon, size: 19, color: colors.primary),
                                const SizedBox(height: 6),
                                Text(
                                  value,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(label, style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            _analyticsPanel(
              context,
              title: 'Business trends',
              icon: Icons.show_chart_rounded,
              children: [
                Wrap(
                  spacing: 7,
                  children: [
                    for (final trend in _AgencyTrend.values)
                      ChoiceChip(
                        label: Text(trend.label),
                        selected: _trend == trend,
                        onSelected: (_) => setState(() {
                          _trend = trend;
                          _selectedPoint = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  '${dates.formatMediumDate(days[selected])} · $selectedLabel',
                  style: theme.textTheme.titleMedium,
                ),
                SizedBox(
                  height: 150,
                  child: LayoutBuilder(
                    builder: (context, area) {
                      void select(double x) => setState(() {
                        _selectedPoint =
                            (((x / area.maxWidth) * (values.length - 1))
                                    .round())
                                .clamp(0, values.length - 1);
                      });
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (event) => select(event.localPosition.dx),
                        onHorizontalDragUpdate: (event) =>
                            select(event.localPosition.dx),
                        child: CustomPaint(
                          size: Size(area.maxWidth, 150),
                          painter: _AgencyTrendPainter(
                            values,
                            selected,
                            colors.primary,
                            colors.outlineVariant,
                            maximum: _trend == _AgencyTrend.revenue
                                ? maxValue
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      dates.formatShortDate(start),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      dates.formatShortDate(end),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Previous day',
                      onPressed: selected == 0
                          ? null
                          : () => setState(() => _selectedPoint = selected - 1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    IconButton(
                      tooltip: 'Next day',
                      onPressed: selected == values.length - 1
                          ? null
                          : () => setState(() => _selectedPoint = selected + 1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ],
            ),
            _analyticsPanel(
              context,
              title: 'Booking sources',
              icon: Icons.donut_large_outlined,
              children: [
                Row(
                  children: [
                    SizedBox.square(
                      dimension: 86,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: bookedOnlineShare,
                              strokeWidth: 11,
                              color: colors.primary,
                              backgroundColor: colors.tertiary,
                            ),
                          ),
                          Text(
                            '${periodBookings.length}',
                            style: theme.textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '●  Online · $online',
                            style: TextStyle(color: colors.primary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '●  Walk-in · $walkIns',
                            style: TextStyle(color: colors.tertiary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _analyticsPanel(
              context,
              title: 'Package performance',
              icon: Icons.luggage_outlined,
              children: [
                Wrap(
                  spacing: 7,
                  children: [
                    ChoiceChip(
                      label: const Text('Bookings'),
                      selected: !_packageRevenue,
                      onSelected: (_) =>
                          setState(() => _packageRevenue = false),
                    ),
                    ChoiceChip(
                      label: const Text('Revenue'),
                      selected: _packageRevenue,
                      onSelected: (_) => setState(() => _packageRevenue = true),
                    ),
                  ],
                ),
                _performanceBars(context, [
                  for (final (package, packageBookings) in packageRows)
                    (
                      package.title,
                      _packageRevenue
                          ? packageBookings.fold<int>(
                              0,
                              (sum, booking) =>
                                  sum +
                                  ((booking.paidAt != null &&
                                          (booking.status ==
                                                  AgencyBookingStatus
                                                      .confirmed ||
                                              booking.status ==
                                                  AgencyBookingStatus
                                                      .completed))
                                      ? booking.amount
                                      : 0),
                            )
                          : packageBookings.length,
                    ),
                ], money: _packageRevenue),
              ],
            ),
            _analyticsPanel(
              context,
              title: 'Deal performance',
              icon: Icons.local_offer_outlined,
              children: [
                Wrap(
                  spacing: 7,
                  children: [
                    ChoiceChip(
                      label: const Text('Redemptions'),
                      selected: !_dealSavings,
                      onSelected: (_) => setState(() => _dealSavings = false),
                    ),
                    ChoiceChip(
                      label: const Text('Savings'),
                      selected: _dealSavings,
                      onSelected: (_) => setState(() => _dealSavings = true),
                    ),
                  ],
                ),
                _performanceBars(context, [
                  for (final (deal, dealBookings) in dealRows)
                    (
                      deal.title,
                      _dealSavings
                          ? dealBookings.fold<int>(
                              0,
                              (sum, booking) => sum + booking.discountAmount,
                            )
                          : dealBookings.length,
                    ),
                ], money: _dealSavings),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Demo performance uses booking dates for the selected period. Revenue includes confirmed and completed bookings after deal savings.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

Widget _analyticsPanel(
  BuildContext context, {
  required String title,
  required IconData icon,
  required List<Widget> children,
}) => Card.outlined(
  margin: const EdgeInsets.only(top: 12),
  child: Padding(
    padding: const EdgeInsets.all(15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  ),
);

Widget _performanceBars(
  BuildContext context,
  List<(String, int)> rows, {
  required bool money,
}) {
  if (rows.isEmpty)
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Text('No activity in this period.'),
    );
  final peak = rows.fold<int>(1, (max, row) => math.max(max, row.$2));
  final colors = Theme.of(context).colorScheme;
  return Column(
    children: [
      for (final (label, amount) in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(money ? _analyticsMoney(amount) : '$amount'),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: amount / peak,
                  minHeight: 7,
                  backgroundColor: colors.surfaceContainerHigh,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _AgencyTrendPainter extends CustomPainter {
  const _AgencyTrendPainter(
    this.values,
    this.selected,
    this.color,
    this.grid, {
    this.maximum,
  });
  final List<double> values;
  final int selected;
  final Color color, grid;
  final double? maximum;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 12.0;
    final chart = Rect.fromLTWH(
      inset,
      inset,
      math.max(0, size.width - inset * 2),
      math.max(0, size.height - inset * 2),
    );
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: .55)
      ..strokeWidth = 1;
    for (var index = 0; index < 4; index++) {
      final y = chart.top + chart.height * index / 3;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }
    if (values.isEmpty) return;
    final rawMaximum = maximum ?? values.fold<double>(0, math.max);
    final maxValue = rawMaximum.isFinite && rawMaximum > 0 ? rawMaximum : 1.0;
    final points = <Offset>[
      for (var index = 0; index < values.length; index++)
        Offset(
          values.length == 1
              ? chart.center.dx
              : chart.left + chart.width * index / (values.length - 1),
          chart.bottom - values[index] / maxValue * chart.height,
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final focus = points[selected.clamp(0, points.length - 1)];
    canvas.drawCircle(focus, 7, Paint()..color = color);
    canvas.drawCircle(focus, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _AgencyTrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.selected != selected ||
      oldDelegate.color != color ||
      oldDelegate.grid != grid ||
      oldDelegate.maximum != maximum;
}
