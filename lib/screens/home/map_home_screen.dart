import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:intl/intl.dart';
import 'package:rxdart/rxdart.dart';

import '../../models/event_category.dart';
import '../../models/event_model.dart';
import '../../services/database_service.dart';
import '../event/event_detail_sheet.dart';

class MapHomeScreen extends StatefulWidget {
  const MapHomeScreen({super.key});

  @override
  State<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends State<MapHomeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final _databaseService = DatabaseService();
  final _locationSubject = BehaviorSubject<GeoPoint>();

  GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<List<EventModel>>? _eventsSubscription;

  LatLng? _currentLatLng;
  List<EventModel> _events = const [];
  bool get _isLoadingEvents =>
      _events.isEmpty && !_isLoadingLocation;

  List<EventModel> get _filteredEvents {
    var result = _events;
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      result = result.where((e) =>
          e.title.toLowerCase().contains(query) ||
          e.description.toLowerCase().contains(query)).toList();
    }
    if (_selectedCategories.isNotEmpty) {
      result = result
          .where((e) => _selectedCategories.contains(e.category))
          .toList();
    }
    return result;
  }

  bool _isLoadingLocation = true;
  String? _locationError;
  String _searchQuery = '';
  final Set<EventCategory> _selectedCategories = {};

  @override
  void initState() {
    super.initState();
    _startLocationAndEventStreams();
  }

  @override
  void dispose() {
    // Cancel streams and controllers
    _positionSubscription?.cancel();
    _eventsSubscription?.cancel();
    _locationSubject.close();
    _mapController?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Ensures location services are enabled and permissions are granted.
  /// Returns true if everything is ready, false otherwise.
  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _isLoadingLocation = false;
        _locationError = 'Location services are disabled.';
      });
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _isLoadingLocation = false;
          _locationError = 'Location permissions are denied.';
        });
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _isLoadingLocation = false;
        _locationError = 'Location permissions are permanently denied.';
      });
      return false;
    }

    return true;
  }

  Future<void> _startLocationAndEventStreams() async {
    final permissionGranted = await _ensureLocationPermission();
    if (!permissionGranted) return;

    final currentPosition = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
    _pushPosition(currentPosition, animateCamera: false);

    // Listen for nearby events based on the location stream.
    _eventsSubscription = _databaseService
        .nearbyEventsStream(centerStream: _locationSubject.stream)
        .listen(
      (events) {
        if (!mounted) return;
        setState(() => _events = events);
      },
      onError: (error) {
        if (!mounted) return;
        setState(() => _locationError = 'Unable to load nearby events: $error');
      },
    );

    // Continuous position updates.
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 20,
      ),
    ).listen((position) => _pushPosition(position));
  }

  Future<void> _searchAddress(String query) async {
    try {
      final locations = await locationFromAddress(query);
      if (locations.isEmpty) return;
      final loc = locations.first;
      final target = LatLng(loc.latitude, loc.longitude);
      await _mapController
          ?.animateCamera(CameraUpdate.newLatLngZoom(target, 15));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Address not found')),
      );
    }
  }

  void _pushPosition(Position position, {bool animateCamera = true}) {
    final latLng = LatLng(position.latitude, position.longitude);
    _locationSubject.add(GeoPoint(position.latitude, position.longitude));
    if (!mounted) return;
    setState(() {
      _currentLatLng = latLng;
      _isLoadingLocation = false;
    });
    if (animateCamera) {
      _mapController?.animateCamera(CameraUpdate.newLatLng(latLng));
    }
  }

  String _eventSnippet(EventModel event) {
    final price = event.price > 0
        ? 'RM ${event.price.toStringAsFixed(2)}'
        : 'Free entry';
    if (event.eventDate == null) return price;
    final date = DateFormat('EEE d MMM, h:mm a').format(event.eventDate!);
    return '$date · $price';
  }

  Set<Marker> _markers() {
    final eventMarkers = _filteredEvents.map((event) {
      return Marker(
        markerId: MarkerId(event.id),
        position: LatLng(event.latitude, event.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(event.category.gmapsHue),
        infoWindow: InfoWindow(
          title: event.title,
          snippet: _eventSnippet(event),
        ),
        onTap: () => _showEventDetails(event),
      );
    }).toSet();

    final currentLocationMarker = _currentLatLng == null
        ? <Marker>{}
        : {
            Marker(
              markerId: const MarkerId('current-user-location'),
              position: _currentLatLng!,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueAzure),
              infoWindow: const InfoWindow(title: 'You are here'),
            ),
          };

    return {...eventMarkers, ...currentLocationMarker};
  }

  Future<void> _recenter() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      _pushPosition(pos);
    } catch (_) {}
  }

  void _showEventDetails(EventModel event) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      builder: (context) => EventDetailSheet(event: event),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLatLng = _currentLatLng;
    return Scaffold(
      body: Stack(
        children: [
          if (_isLoadingLocation)
            const Center(child: CircularProgressIndicator())
          else if (currentLatLng == null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _locationError ?? 'Unable to resolve your location.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            GoogleMap(
              key: ValueKey('${_searchQuery}-${_selectedCategories.hashCode}'),
              initialCameraPosition: CameraPosition(
                target: currentLatLng,
                zoom: 14.5,
              ),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              markers: _markers(),
              onMapCreated: (controller) => _mapController = controller,
            ),
          // Search bar
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Material(
                  elevation: 2,
                  borderRadius: BorderRadius.circular(8),
                  color: Theme.of(context).colorScheme.surface,
                  child: TextField(
                    controller: _searchCtrl,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Search events…',
                      border: InputBorder.none,
                      suffixIcon: Icon(Icons.search),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    onChanged: (value) => setState(() => _searchQuery = value),
                    onSubmitted: _searchAddress,
                  ),
                ),
                if (_searchQuery.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_filteredEvents.length} events',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                if (_isLoadingEvents)
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: List.generate(4, (_) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 800),
                          width: 80,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      )),
                    ),
                  )
                else
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: EventCategory.values.map((cat) {
                        final selected = _selectedCategories.contains(cat);
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(cat.label, style: const TextStyle(fontSize: 13)),
                            selected: selected,
                            onSelected: (on) {
                              setState(() {
                                if (on) {
                                  _selectedCategories.add(cat);
                                } else {
                                  _selectedCategories.remove(cat);
                                }
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
            ),
            // Error overlay
            if (_locationError != null && currentLatLng != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 96,
                child: Material(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _locationError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              ),
            // Recenter FAB
            if (currentLatLng != null)
              Positioned(
                right: 16,
                bottom: 96,
                child: FloatingActionButton.small(
                  onPressed: _recenter,
                  heroTag: 'recenter',
                  child: const Icon(Icons.my_location),
                ),
              ),
          ],
      ),
    );
  }
}
