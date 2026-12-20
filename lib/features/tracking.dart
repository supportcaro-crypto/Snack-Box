import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/brand.dart';
import '../core/ui.dart';
import '../core/wassel_data.dart';

LatLng mapPoint(Json point) =>
    LatLng((point['lat'] as num).toDouble(), (point['lng'] as num).toDouble());

TileLayer wasselTiles() => TileLayer(
  urlTemplate: const String.fromEnvironment(
    'WASSEL_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  ),
  userAgentPackageName: 'app.supportcaro.wassel',
  maxNativeZoom: 19,
);

Widget mapAttribution(BuildContext context) =>
    SimpleAttributionLayer.singleLink(
      text: const String.fromEnvironment(
        'WASSEL_TILE_ATTRIBUTION',
        defaultValue: '© OpenStreetMap',
      ),
      onTap: () =>
          openLink(context, Uri.https('www.openstreetmap.org', '/copyright')),
    );

class RoadMap extends StatelessWidget {
  const RoadMap({
    required this.origin,
    required this.destination,
    required this.path,
    this.courier,
    super.key,
  });
  final LatLng origin, destination;
  final List<dynamic> path;
  final LatLng? courier;

  Marker pin(
    LatLng point,
    IconData icon,
    Color background,
    Color foreground,
    String label,
  ) => Marker(
    point: point,
    width: 42,
    height: 42,
    child: Tooltip(
      message: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 9,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Icon(icon, color: foreground, size: 21),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final route = path.cast<Json>().map(mapPoint).toList();
    final bounds = LatLngBounds.fromPoints([origin, destination, ...route]);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: 320,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: origin,
            initialZoom: 16,
            initialCameraFit: origin == destination && route.length < 2
                ? null
                : CameraFit.bounds(
                    bounds: bounds,
                    padding: const EdgeInsets.all(48),
                    maxZoom: 17,
                  ),
            maxZoom: 19,
          ),
          children: [
            wasselTiles(),
            if (route.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: route,
                    strokeWidth: 6,
                    color: navy,
                    borderStrokeWidth: 3,
                    borderColor: Colors.white,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                pin(
                  origin,
                  Icons.restaurant_rounded,
                  navy,
                  Colors.white,
                  'المطعم',
                ),
                pin(
                  destination,
                  Icons.home_rounded,
                  navy,
                  Colors.white,
                  'عنوان التسليم',
                ),
                if (courier != null)
                  pin(courier!, Icons.delivery_dining, gold, navy, 'المندوب'),
              ],
            ),
            mapAttribution(context),
          ],
        ),
      ),
    );
  }
}

class TrackingPage extends StatefulWidget {
  const TrackingPage(this.api, this.order, {super.key});
  final WasselData api;
  final Json order;

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage> {
  Timer? timer;
  LatLng? courier;
  bool loading = false;
  String status = 'جارٍ تحديد موقع المندوب…';

  @override
  void initState() {
    super.initState();
    updateLocation();
    timer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => updateLocation(),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> updateLocation() async {
    if (loading) return;
    loading = true;
    try {
      final result = await widget.api.call(
        'GET',
        'market/tracking/${widget.order["id"]}',
      );
      if (!mounted) return;
      final location = result['location'] as Json?;
      final done = result['state'] == 'done';
      if (done) timer?.cancel();
      setState(() {
        courier = location == null ? null : mapPoint(location);
        status = done
            ? 'تم التسليم'
            : location == null
            ? 'بانتظار تحديث موقع المندوب'
            : 'المندوب بالطريق إليك';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          courier = null;
          status = 'تعذّر تحديث الموقع. سنحاول مجدداً';
        });
      }
    } finally {
      loading = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('تتبّع الطلب')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.delivery_dining),
            title: Text(status),
            subtitle: Text(widget.order['restaurant']),
          ),
        ),
        const SizedBox(height: 12),
        RoadMap(
          origin: mapPoint(widget.order),
          destination: mapPoint(widget.order['destination']),
          path: widget.order['route'] as List? ?? [],
          courier: courier,
        ),
      ],
    ),
  );
}
