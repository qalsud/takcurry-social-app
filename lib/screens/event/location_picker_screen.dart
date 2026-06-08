import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

/// Shows a full‑screen map. Users can tap anywhere to place a marker.
/// When they press the "Select Location" button the chosen position is
/// returned via `Navigator.pop(context, LatLng)`. If the user backs out, `null`
/// is returned.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({Key? key}) : super(key: key);

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  GoogleMapController? _controller;
  final TextEditingController _searchCtrl = TextEditingController();
  LatLng? _pickedLocation;
  LatLng? _currentLocation;

  @override
  void initState() {
    super.initState();
    _determineCurrentLocation();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _determineCurrentLocation() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      setState(() {
        _currentLocation = LatLng(pos.latitude, pos.longitude);
        _pickedLocation = _currentLocation;
      });
    } catch (_) {
      // Fallback to a generic centre (Singapore)
      setState(() {
        _currentLocation = const LatLng(1.3521, 103.8198);
        _pickedLocation = _currentLocation;
      });
    }
  }

  void _onMapTap(LatLng latLng) {
    setState(() => _pickedLocation = latLng);
  }

  Future<void> _searchAndMove(String query) async {
    try {
      final locations = await locationFromAddress(query);
      if (locations.isEmpty) return;
      final loc = locations.first;
      final target = LatLng(loc.latitude, loc.longitude);
      await _controller?.animateCamera(CameraUpdate.newLatLngZoom(target, 15));
      setState(() => _pickedLocation = target);
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Address not found')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialCamera = CameraPosition(
      target: _currentLocation ?? const LatLng(1.3521, 103.8198),
      zoom: 14,
    );

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: initialCamera,
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            onMapCreated: (c) => _controller = c,
            onTap: _onMapTap,
            onCameraMove: (cameraPosition) {
              setState(() => _pickedLocation = cameraPosition.target);
            },
          ),
          const Align(
            alignment: Alignment.center,
            child: Icon(Icons.location_on, size: 36, color: Colors.redAccent),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search address…',
                border: InputBorder.none,
                suffixIcon: Icon(Icons.search),
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                filled: true,
                fillColor: Colors.white,
              ),
              onSubmitted: _searchAndMove,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_pickedLocation != null) {
            Navigator.of(context).pop(_pickedLocation);
          }
        },
        icon: const Icon(Icons.check),
        label: const Text('Select Location'),
      ),
    );
  }
}
