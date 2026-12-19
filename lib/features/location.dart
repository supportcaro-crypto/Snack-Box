import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/ui.dart';
import '../core/wassel_data.dart';

class DeliveryPoint {
  const DeliveryPoint(this.coordinates, [this.accuracy = 0]);
  final LatLng coordinates;
  final double accuracy;
  Json get fields => {
    'lat': coordinates.latitude,
    'lng': coordinates.longitude,
    'acc': accuracy,
  };
}

class LocationPage extends StatefulWidget {
  const LocationPage({this.initial, super.key});
  final DeliveryPoint? initial;
  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage> {
  final map = MapController();
  late DeliveryPoint point =
      widget.initial ?? const DeliveryPoint(LatLng(33.5138, 36.2765));
  bool loading = false;

  Future<void> locate() async {
    setState(() => loading = true);
    await action(context, () async {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const WasselException('فعّل خدمة الموقع على جهازك');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const WasselException(
          'اسمح للتطبيق بالوصول إلى موقعك أو حدد الموقع على الخريطة',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(
        () => point = DeliveryPoint(
          LatLng(position.latitude, position.longitude),
          position.accuracy,
        ),
      );
      map.move(point.coordinates, 16);
    });
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('تحديد الموقع')),
    body: Column(
      children: [
        Expanded(
          child: FlutterMap(
            mapController: map,
            options: MapOptions(
              initialCenter: point.coordinates,
              initialZoom: 14,
              maxZoom: 19,
              onTap: (_, coordinates) =>
                  setState(() => point = DeliveryPoint(coordinates)),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'app.supportcaro.wassel',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: point.coordinates,
                    child: const Icon(Icons.location_on, size: 39, color: wine),
                  ),
                ],
              ),
              SimpleAttributionLayer.singleLink(
                text: '© OpenStreetMap',
                onTap: () => openLink(
                  context,
                  Uri.https('www.openstreetmap.org', '/copyright'),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: loading ? null : locate,
                  icon: const Icon(Icons.my_location),
                  label: Text(loading ? 'جارٍ التحديد' : 'موقعي'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, point),
                    child: const Text('تأكيد الموقع'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
