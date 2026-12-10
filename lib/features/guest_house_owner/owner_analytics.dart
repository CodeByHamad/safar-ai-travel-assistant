import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import 'owner_business_stats.dart';
import 'owner_demo_data.dart';

String _pkr(num value) =>
    'PKR ${value.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';

enum _Period {
  today('Today'),
  week('Last 7 days'),
  month('Last 30 days'),
  currentMonth('This month'),
  custom('Custom');

  const _Period(this.label);
  final String label;
}

enum _Trend {
  revenue('Revenue'),
  bookings('Bookings'),
  occupancy('Occupancy');

  const _Trend(this.label);
  final String label;
}

class OwnerAnalytics extends StatefulWidget {
  const OwnerAnalytics({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerAnalytics> createState() => _OwnerAnalyticsState();
}

class _OwnerAnalyticsState extends State<OwnerAnalytics> {
  _Period _period = _Period.week;
  _Trend _trend = _Trend.revenue;
  DateTimeRange? _custom;
  int? _point;
  bool _roomRevenue = false;
  bool _campaignSavings = false;

  DateTimeRange _range(DateTime today) =>
      _period == _Period.custom && _custom != null
      ? _custom!
      : DateTimeRange(
          start: switch (_period) {
            _Period.today => today,
            _Period.week => DateUtils.addDaysToDate(today, -6),
            _Period.month => DateUtils.addDaysToDate(today, -29),
            _Period.currentMonth => DateTime(today.year, today.month),
            _Period.custom => today,
          },
          end: today,
        );

  Future<void> _choose(_Period period, DateTime today) async {
    if (period == _Period.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(today.year - 1),
        lastDate: today,
        initialDateRange: _range(today),
      );
      if (!mounted || picked == null) return;
      _custom = picked;
    }
    setState(() {
      _period = period;
      _point = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Business analytics')),
      body: ListenableBuilder(
        listenable: Listenable.merge([widget.property, widget.repository]),
        builder: (context, child) {
          final now = DateTime.now();
          final today = DateUtils.dateOnly(now);
          final range = _range(today);
          final stats = OwnerBusinessStats(
            widget.property,
            widget.repository,
            range,
            now,
          );
          final trend = stats.daily
              .map<double>(
                (day) => switch (_trend) {
                  _Trend.revenue => day.revenue.toDouble(),
                  _Trend.bookings => day.bookings.toDouble(),
                  _Trend.occupancy =>
                    day.capacity == 0
                        ? 0
                        : (day.occupied / day.capacity).clamp(0, 1),
                },
              )
              .toList();
          final selected = (_point ?? trend.length - 1).clamp(
            0,
            trend.length - 1,
          );
          final rooms = stats.rooms.entries.toList()
            ..sort(
              (a, b) => (_roomRevenue
                  ? b.value.revenue.compareTo(a.value.revenue)
                  : b.value.bookings.compareTo(a.value.bookings)),
            );
          final campaigns = stats.campaigns.values.toList()
            ..sort(
              (a, b) => (_campaignSavings
                  ? b.value.savings.compareTo(a.value.savings)
                  : b.value.bookings.compareTo(a.value.bookings)),
            );
          String percent(double value) =>
              '${(value * 100).toStringAsFixed(1)}%';
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.property.profile.name,
                style: theme.textTheme.titleMedium,
              ),
              Text(
                '${dates.formatMediumDate(range.start)} – ${dates.formatMediumDate(range.end)}',
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final period in _Period.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(period.label),
                          selected: _period == period,
                          onSelected: (_) => _choose(period, today),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: colors.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Revenue received',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        _pkr(stats.revenue),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Payments and checkout charges recorded in this period',
                        style: TextStyle(color: colors.onPrimaryContainer),
                      ),
                    ],
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, area) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, value, icon) in [
                      (
                        'Confirmed value',
                        _pkr(stats.confirmed),
                        Icons.event_available_outlined,
                      ),
                      (
                        'Completed revenue',
                        _pkr(stats.completed),
                        Icons.task_alt,
                      ),
                      (
                        'Pending payments',
                        _pkr(stats.pending),
                        Icons.timelapse,
                      ),
                      ('Recorded refunds', _pkr(0), Icons.undo),
                      (
                        'Reservations',
                        '${stats.reservations}',
                        Icons.calendar_month_outlined,
                      ),
                      (
                        'Occupancy',
                        percent(stats.occupancy),
                        Icons.bed_outlined,
                      ),
                      (
                        'Avg. booking value',
                        _pkr(stats.averageValue),
                        Icons.receipt_long_outlined,
                      ),
                      (
                        'Avg. stay',
                        '${stats.averageNights.toStringAsFixed(1)} nights',
                        Icons.nights_stay_outlined,
                      ),
                      (
                        'Cancellation rate',
                        percent(stats.cancellationRate),
                        Icons.event_busy_outlined,
                      ),
                    ])
                      SizedBox(
                        width: area.maxWidth < 290
                            ? area.maxWidth
                            : (area.maxWidth - 8) / 2,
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
                ),
              ),
              _AnalyticsPanel(
                title: 'Business trends',
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final mode in _Trend.values)
                        ChoiceChip(
                          label: Text(mode.label),
                          selected: _trend == mode,
                          onSelected: (_) => setState(() => _trend = mode),
                        ),
                    ],
                  ),
                  Text(
                    '${dates.formatMediumDate(stats.daily[selected].date)} · ${switch (_trend) {
                      _Trend.revenue => _pkr(trend[selected]),
                      _Trend.bookings => '${trend[selected].round()} bookings',
                      _Trend.occupancy => percent(trend[selected]),
                    }}',
                    style: theme.textTheme.titleMedium,
                  ),
                  SizedBox(
                    height: 142,
                    child: LayoutBuilder(
                      builder: (context, area) {
                        void select(double x) => setState(() {
                          _point =
                              (((x - 12) / (area.maxWidth - 24)) *
                                      (trend.length - 1))
                                  .round()
                                  .clamp(0, trend.length - 1);
                        });
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (event) => select(event.localPosition.dx),
                          onHorizontalDragUpdate: (event) =>
                              select(event.localPosition.dx),
                          child: CustomPaint(
                            size: Size(area.maxWidth, 142),
                            painter: _TrendPainter(
                              trend,
                              selected,
                              colors.primary,
                              colors.outlineVariant,
                              maximum: _trend == _Trend.occupancy ? 1 : null,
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
                        dates.formatShortDate(range.start),
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        dates.formatShortDate(range.end),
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
                            : () => setState(() => _point = selected - 1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        tooltip: 'Next day',
                        onPressed: selected == trend.length - 1
                            ? null
                            : () => setState(() => _point = selected + 1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ],
              ),
              _AnalyticsPanel(
                title: 'Booking sources',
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
                                value: stats.reservations == 0
                                    ? 0
                                    : stats.online / stats.reservations,
                                strokeWidth: 11,
                                color: colors.primary,
                                backgroundColor: stats.reservations == 0
                                    ? colors.surfaceContainerHighest
                                    : colors.tertiary,
                                semanticsLabel:
                                    '${stats.online} online, ${stats.walkIns} walk-in',
                              ),
                            ),
                            Text(
                              '${stats.reservations}',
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
                              '●  Online · ${stats.online}',
                              style: TextStyle(color: colors.primary),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '●  Walk-in · ${stats.walkIns}',
                              style: TextStyle(color: colors.tertiary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              _AnalyticsPanel(
                title: 'Room performance',
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Most booked'),
                        selected: !_roomRevenue,
                        onSelected: (_) => setState(() => _roomRevenue = false),
                      ),
                      ChoiceChip(
                        label: const Text('Revenue'),
                        selected: _roomRevenue,
                        onSelected: (_) => setState(() => _roomRevenue = true),
                      ),
                    ],
                  ),
                  _PerformanceBars(
                    rows: [
                      for (final row in rooms)
                        (
                          row.key,
                          _roomRevenue ? row.value.revenue : row.value.bookings,
                        ),
                    ],
                    money: _roomRevenue,
                  ),
                ],
              ),
              _AnalyticsPanel(
                title: 'Campaign performance',
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Bookings'),
                        selected: !_campaignSavings,
                        onSelected: (_) =>
                            setState(() => _campaignSavings = false),
                      ),
                      ChoiceChip(
                        label: const Text('Savings'),
                        selected: _campaignSavings,
                        onSelected: (_) =>
                            setState(() => _campaignSavings = true),
                      ),
                    ],
                  ),
                  _PerformanceBars(
                    rows: [
                      for (final row in campaigns)
                        (
                          row.key,
                          _campaignSavings
                              ? row.value.savings
                              : row.value.bookings,
                        ),
                    ],
                    money: _campaignSavings,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Reservation metrics use the request date. Received revenue uses payment dates. Completed revenue uses checkout dates. Occupancy uses recorded stays and current room inventory. The demo has no refund transactions.',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AnalyticsPanel extends StatelessWidget {
  const _AnalyticsPanel({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );
}

class _PerformanceBars extends StatelessWidget {
  const _PerformanceBars({required this.rows, required this.money});
  final List<(String, int)> rows;
  final bool money;
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text('No activity in this period'),
      );
    }
    final max = rows.fold(1, (peak, row) => math.max(peak, row.$2));
    return Column(
      children: [
        for (final (label, amount) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(label)),
                    Text(money ? _pkr(amount) : '$amount'),
                  ],
                ),
                const SizedBox(height: 5),
                LinearProgressIndicator(
                  value: amount / max,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(
    this.values,
    this.selected,
    this.accent,
    this.grid, {
    this.maximum,
  });
  final List<double> values;
  final int selected;
  final Color accent, grid;
  final double? maximum;

  @override
  void paint(Canvas canvas, Size size) {
    final low = size.height - 12;
    final high = maximum ?? values.fold<double>(1.0, math.max);
    final gridPaint = Paint()..color = grid;
    for (var i = 0; i < 4; i++) {
      final y = 12 + (low - 12) * i / 3;
      canvas.drawLine(Offset(12, y), Offset(size.width - 12, y), gridPaint);
    }
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          values.length == 1
              ? size.width / 2
              : 12 + (size.width - 24) * i / (values.length - 1),
          low - (low - 12) * values[i] / high,
        ),
    ];
    final line = Path()..addPolygon(points, false);
    final area = Path.from(line)
      ..lineTo(points.last.dx, low)
      ..lineTo(points.first.dx, low)
      ..close();
    canvas.drawPath(area, Paint()..color = accent.withValues(alpha: .10));
    canvas.drawPath(
      line,
      Paint()
        ..color = accent
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    final point = points[selected];
    canvas.drawLine(Offset(point.dx, 12), Offset(point.dx, low), gridPaint);
    canvas.drawCircle(point, 5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.selected != selected ||
      oldDelegate.accent != accent ||
      oldDelegate.grid != grid ||
      oldDelegate.maximum != maximum;
}
