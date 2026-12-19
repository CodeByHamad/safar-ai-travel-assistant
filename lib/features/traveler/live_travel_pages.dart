import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'travel_data_api.dart';

class ProviderLocationPage extends StatefulWidget {
  const ProviderLocationPage({
    super.key,
    required this.location,
    required this.title,
  });
  final String location, title;
  @override
  State<ProviderLocationPage> createState() => _ProviderLocationPageState();
}

class _ProviderLocationPageState extends State<ProviderLocationPage> {
  final _api = TravelDataApi(), _map = MapController();
  late final _destination = TextEditingController(text: widget.location);
  final _origin = TextEditingController();
  TravelPlace? _end, _start;
  Map<String, dynamic>? _route;
  List<LatLng> _line = [];
  bool _busy = false, _guiding = false;
  String? _error;
  StreamSubscription<Position>? _positions;
  int _nextStep = 0;
  @override
  void initState() {
    super.initState();
    _locateDestination();
  }

  @override
  void dispose() {
    _positions?.cancel();
    _destination.dispose();
    _origin.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<TravelPlace?> _choosePlace(String query) async {
    final options = await _api.places(query);
    if (!mounted) return null;
    if (options.isEmpty)
      throw const TravelDataException(
        'No matching place was found. Try the city, area, or a nearby landmark.',
      );
    if (options.length == 1) return options.first;
    return showModalBottomSheet<TravelPlace>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 360,
          child: ListView(
            children: [
              const ListTile(
                title: Text(
                  'Choose the matching location',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              for (final p in options)
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(p.name),
                  subtitle: Text(p.type),
                  onTap: () => Navigator.pop(context, p),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _locateDestination() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await _choosePlace(_destination.text.trim());
      if (!mounted || p == null) return;
      setState(() {
        _positions?.cancel();
        _guiding = false;
        _end = p;
        _route = null;
        _line = [];
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _map.move(LatLng(p.latitude, p.longitude), 14);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Position> _position() async {
    if (!await Geolocator.isLocationServiceEnabled())
      throw const TravelDataException(
        'Turn on device location, or enter your starting point.',
      );
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied)
      permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever)
      throw const TravelDataException(
        'Location access was not granted. You can enter your starting point instead.',
      );
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
  }

  Future<void> _directions({bool gps = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_busy || _end == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      TravelPlace? p;
      if (gps) {
        final pos = await _position();
        p = TravelPlace(
          name: 'Your location',
          latitude: pos.latitude,
          longitude: pos.longitude,
        );
      } else {
        p = await _choosePlace(_origin.text.trim());
      }
      if (p == null) return;
      final data = await _api.post('/v1/travel/route', {
        'start': p.point,
        'end': _end!.point,
      });
      if (!mounted) return;
      final line = (data['coordinates'] as List)
          .map(
            (v) => LatLng((v[1] as num).toDouble(), (v[0] as num).toDouble()),
          )
          .toList();
      setState(() {
        _start = p;
        _route = data;
        _line = line;
        _nextStep = 0;
      });
      _map.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(line),
          padding: const EdgeInsets.all(45),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _instruction(Map step) {
    final action = '${step['type']} ${step['modifier']}'.trim().replaceAll(
      '_',
      ' ',
    );
    return '${action.isEmpty ? 'Continue' : action[0].toUpperCase() + action.substring(1)}${(step['name'] as String? ?? '').isEmpty ? '' : ' onto ${step['name']}'}';
  }

  Future<void> _guide() async {
    if (_guiding) {
      await _positions?.cancel();
      if (mounted) setState(() => _guiding = false);
      return;
    }
    try {
      await _position();
      if (!mounted) return;
      setState(() => _guiding = true);
      _positions =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            (p) {
              if (!mounted) return;
              final steps = (_route?['steps'] as List? ?? []);
              var nearest = _nextStep;
              var distance = double.infinity;
              for (var i = _nextStep; i < steps.length; i++) {
                final at = steps[i]['location'] as List;
                final d = Geolocator.distanceBetween(
                  p.latitude,
                  p.longitude,
                  (at[1] as num).toDouble(),
                  (at[0] as num).toDouble(),
                );
                if (d < distance) {
                  nearest = i;
                  distance = d;
                }
              }
              setState(() {
                _start = TravelPlace(
                  name: 'Your location',
                  latitude: p.latitude,
                  longitude: p.longitude,
                );
                _nextStep = (nearest + (distance < 30 ? 1 : 0)).clamp(
                  0,
                  (steps.length - 1).clamp(0, 10000),
                );
              });
              _map.move(LatLng(p.latitude, p.longitude), 16);
            },
            onError: (Object e) {
              if (mounted)
                setState(() {
                  _error = 'Location updates stopped. You can still view the saved route.';
                  _guiding = false;
                });
            },
          );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final steps = _route?['steps'] as List? ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Column(
              children: [
                TextField(
                  controller: _destination,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _locateDestination(),
                  decoration: InputDecoration(
                    hintText: 'Provider address or landmark',
                    prefixIcon: const Icon(Icons.place_outlined),
                    suffixIcon: IconButton(
                      onPressed: _busy ? null : _locateDestination,
                      icon: const Icon(Icons.search),
                    ),
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _origin,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _directions(),
                        decoration: InputDecoration(
                          hintText: 'Enter your starting point',
                          prefixIcon: const Icon(Icons.trip_origin),
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Use my location',
                      onPressed: _busy || _end == null
                          ? null
                          : () => _directions(gps: true),
                      icon: const Icon(Icons.my_location),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(_error!, style: TextStyle(color: c.error)),
            ),
          Expanded(
            child: _end == null
                ? Center(
                    child: Text(
                      _busy
                          ? 'Finding the provider location…'
                          : 'Search the provider address to load the map.',
                    ),
                  )
                : Stack(
                    children: [
                      FlutterMap(
                        mapController: _map,
                        options: MapOptions(
                          initialCenter: LatLng(
                            _end!.latitude,
                            _end!.longitude,
                          ),
                          initialZoom: 14,
                          onLongPress: (tap, p) {
                            if (_busy) return;
                            _positions?.cancel();
                            setState(() {
                              _guiding = false;
                              _end = TravelPlace(
                                name: 'Adjusted destination pin',
                                latitude: p.latitude,
                                longitude: p.longitude,
                              );
                              _route = null;
                              _line = [];
                            });
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.example.safar_ai',
                            maxZoom: 19,
                          ),
                          if (_line.isNotEmpty)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _line,
                                  color: c.primary,
                                  strokeWidth: 5,
                                ),
                              ],
                            ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(_end!.latitude, _end!.longitude),
                                width: 44,
                                height: 44,
                                child: const Icon(
                                  Icons.location_pin,
                                  color: Colors.deepOrange,
                                  size: 44,
                                ),
                              ),
                              if (_start != null)
                                Marker(
                                  point: LatLng(
                                    _start!.latitude,
                                    _start!.longitude,
                                  ),
                                  width: 28,
                                  height: 28,
                                  child: Icon(
                                    Icons.my_location,
                                    color: c.primary,
                                    size: 28,
                                  ),
                                ),
                            ],
                          ),
                          const RichAttributionWidget(
                            attributions: [
                              TextSourceAttribution(
                                'OpenStreetMap contributors · ODbL',
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_guiding && steps.isNotEmpty)
                        Positioned(
                          top: 12,
                          left: 14,
                          right: 14,
                          child: Card.filled(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                _instruction(steps[_nextStep] as Map),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _end?.name ?? widget.location,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const Text(
                    'Address match — confirm the pin. Long-press the map to adjust it.',
                    style: TextStyle(fontSize: 11),
                  ),
                  if (_route != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        '${((_route!['distance'] as num) / 1000).toStringAsFixed(1)} km · ${((_route!['duration'] as num) / 60).ceil()} min driving',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy || _end == null
                              ? null
                              : () => _directions(
                                  gps: _origin.text.trim().isEmpty,
                                ),
                          icon: const Icon(Icons.directions),
                          label: const Text('Get Route'),
                        ),
                      ),
                      if (_route != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _guide,
                            icon: Icon(
                              _guiding
                                  ? Icons.stop_circle_outlined
                                  : Icons.navigation_outlined,
                            ),
                            label: Text(_guiding ? 'Stop' : 'Start Guidance'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (steps.isNotEmpty)
                    TextButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        showDragHandle: true,
                        builder: (ctx) => ListView(
                          children: [
                            for (final s in steps)
                              ListTile(
                                leading: const Icon(Icons.turn_right),
                                title: Text(_instruction(s as Map)),
                                subtitle: Text(
                                  '${(s['distance'] as num).round()} m',
                                ),
                              ),
                          ],
                        ),
                      ),
                      child: const Text('View Route Steps'),
                    ),
                  const Text(
                    'Driving directions by OSRM / OpenStreetMap. Follow road signs and current conditions.',
                    style: TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProviderWeatherPage extends StatefulWidget {
  const ProviderWeatherPage({super.key, required this.location});
  final String location;
  @override
  State<ProviderWeatherPage> createState() => _ProviderWeatherPageState();
}

class _ProviderWeatherPageState extends State<ProviderWeatherPage> {
  final _api = TravelDataApi();
  late final _query = TextEditingController(text: widget.location);
  List<TravelPlace> _places = [];
  TravelPlace? _place;
  Map<String, dynamic>? _weather;
  String? _error;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final places = await _api.places(_query.text.trim());
      if (!mounted) return;
      if (places.isEmpty)
        throw const TravelDataException(
          'No matching region was found. Search the city or a nearby town.',
        );
      setState(() => _places = places);
      await _forecast(places.first);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forecast(TravelPlace p) async {
    final d = await _api.post('/v1/travel/weather', {'point': p.point});
    if (mounted)
      setState(() {
        _place = p;
        _weather = d;
        _error = null;
      });
  }

  IconData _icon(int code) => switch (code) {
    0 => Icons.wb_sunny_outlined,
    1 || 2 || 3 => Icons.cloud_outlined,
    >= 71 && <= 77 || 85 || 86 => Icons.ac_unit,
    >= 95 => Icons.thunderstorm_outlined,
    _ => Icons.water_drop_outlined,
  };
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context),
        w = _weather,
        now = w?['current'] as Map?,
        daily = w?['daily'] as Map?,
        hourly = w?['hourly'] as Map?;
    String degree(dynamic n) => n is num ? '${n.round()}°' : '—';
    final currentCode = (now?['weather_code'] as num? ?? 0).toInt();
    return Scaffold(
      appBar: AppBar(title: const Text('Weather')),
      body: RefreshIndicator(
        onRefresh: () async {
          if (_place != null) {
            try {
              await _forecast(_place!);
            } catch (e) {
              if (mounted) setState(() => _error = e.toString());
            }
          }
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            TextField(
              controller: _query,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Search a city or region',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  onPressed: _busy ? null : _search,
                  icon: const Icon(Icons.arrow_forward),
                ),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_error!),
                ),
              ),
            if (_places.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _places
                      .indexOf(_place ?? _places.first)
                      .clamp(0, _places.length - 1),
                  decoration: const InputDecoration(
                    labelText: 'Forecast location',
                  ),
                  items: [
                    for (var i = 0; i < _places.length; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(
                          _places[i].name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (i) async {
                    if (i == null) return;
                    try {
                      await _forecast(_places[i]);
                    } catch (e) {
                      if (mounted) setState(() => _error = e.toString());
                    }
                  },
                ),
              ),
            if (now != null && daily != null && hourly != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.colorScheme.primary,
                      const Color(0xFF245C83),
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      _place!.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Icon(_icon(currentCode), size: 64, color: Colors.white),
                    Text(
                      degree(now['temperature_2m']),
                      style: const TextStyle(
                        fontSize: 68,
                        fontWeight: FontWeight.w300,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      weatherLabel(currentCode),
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'H ${degree((daily['temperature_2m_max'] as List).first)}   L ${degree((daily['temperature_2m_min'] as List).first)}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Updated ${now['time']} · ${w!['timezone']}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _stat(
                        Icons.water_drop_outlined,
                        'Humidity',
                        '${now['relative_humidity_2m']}%',
                      ),
                      _stat(Icons.air, 'Wind', '${now['wind_speed_10m']} km/h'),
                      _stat(
                        Icons.thermostat_outlined,
                        'Feels Like',
                        degree(now['apparent_temperature']),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Next 24 Hours',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 114,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 24,
                  separatorBuilder: (_, i) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final times = hourly['time'] as List;
                    final start = times.indexWhere(
                      (t) => t.toString().compareTo(now['time'] as String) >= 0,
                    );
                    final at = ((start < 0 ? 0 : start) + i).clamp(
                      0,
                      times.length - 1,
                    );
                    return SizedBox(
                      width: 72,
                      child: Card.filled(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Text(times[at].toString().split('T').last),
                              Icon(
                                _icon(
                                  (hourly['weather_code'][at] as num).toInt(),
                                ),
                              ),
                              Text(
                                degree(hourly['temperature_2m'][at]),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${hourly['precipitation_probability'][at]}%',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '7-Day Forecast',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Card.outlined(
                child: Column(
                  children: [
                    for (var i = 0; i < (daily['time'] as List).length; i++)
                      ListTile(
                        leading: Icon(
                          _icon((daily['weather_code'][i] as num).toInt()),
                        ),
                        title: Text(
                          i == 0
                              ? 'Today'
                              : MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(
                                  DateTime.parse(daily['time'][i] as String),
                                ),
                        ),
                        subtitle: Text(
                          '${weatherLabel((daily['weather_code'][i] as num).toInt())} · Rain ${daily['precipitation_probability_max'][i]}%',
                        ),
                        trailing: Text(
                          '${degree(daily['temperature_2m_max'][i])} / ${degree(daily['temperature_2m_min'][i])}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Weather data: Open-Meteo.com (CC BY 4.0). Location: OpenStreetMap contributors. Forecasts describe the selected area and can change.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(IconData icon, String label, String value) => Column(
    children: [
      Icon(icon),
      const SizedBox(height: 5),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      Text(label, style: const TextStyle(fontSize: 11)),
    ],
  );
}
