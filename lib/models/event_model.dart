import 'package:cloud_firestore/cloud_firestore.dart';

import 'event_category.dart';

class EventModel {
  const EventModel({
    required this.id,
    required this.title,
    required this.description,
    required this.hostId,
    required this.hostName,
    required this.price,
    required this.latitude,
    required this.longitude,
    required this.geohash,
    required this.participants,
    this.imageUrl,
    this.eventDate,
    this.category = EventCategory.other,
    this.maxAttendees,
  });

  final String id;
  final String title;
  final String description;
  final String hostId;
  final String hostName;
  final double price;
  final double latitude;
  final double longitude;
  final String geohash;
  final List<Map<String, String>> participants;
  final String? imageUrl;
  final DateTime? eventDate;
  final EventCategory category;
  final int? maxAttendees;

  factory EventModel.fromJson(Map<String, dynamic> json, {String id = ''}) {
    final position = json['position'];
    String parsedGeohash = '';
    GeoPoint parsedGeoPoint = const GeoPoint(0, 0);

    if (position is Map<String, dynamic>) {
      final geohashValue = position['geohash'];
      if (geohashValue is String) {
        parsedGeohash = geohashValue;
      }

      final geopointValue = position['geopoint'];
      if (geopointValue is GeoPoint) {
        parsedGeoPoint = geopointValue;
      } else {
        final nestedGeoPoint = position['geopoint'];
        if (nestedGeoPoint is Map<String, dynamic>) {
          final latitude = nestedGeoPoint['latitude'];
          final longitude = nestedGeoPoint['longitude'];
          if (latitude is num && longitude is num) {
            parsedGeoPoint = GeoPoint(
              latitude.toDouble(),
              longitude.toDouble(),
            );
          }
        }
      }
    }

    final explicitLatitude = json['latitude'];
    final explicitLongitude = json['longitude'];

    final participantsRaw = json['participants'];
    List<Map<String, String>> participants = [];
    if (participantsRaw is List) {
      participants = participantsRaw
          .whereType<Map>()
          .map((e) => {
                'uid': e['uid']?.toString() ?? '',
                'name': e['name']?.toString() ?? '',
              })
          .toList();
    }
    final eventDateRaw = json['eventDate'];
    final categoryStr = json['category'] as String? ?? 'other';
    return EventModel(
      id: id.isNotEmpty ? id : (json['id'] as String? ?? ''),
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      hostId: json['hostId'] as String? ?? '',
      hostName: json['hostName'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      latitude: explicitLatitude is num
          ? explicitLatitude.toDouble()
          : parsedGeoPoint.latitude,
      longitude: explicitLongitude is num
          ? explicitLongitude.toDouble()
          : parsedGeoPoint.longitude,
      geohash: json['geohash'] as String? ?? parsedGeohash,
      participants: participants,
      imageUrl: json['imageUrl'] as String?,
      eventDate: (eventDateRaw is Timestamp) ? eventDateRaw.toDate() : null,
      category: EventCategory.values.firstWhere(
        (c) => c.name == categoryStr,
        orElse: () => EventCategory.other,
      ),
      maxAttendees: (json['maxAttendees'] as num?)?.toInt(),
    );
  }

  factory EventModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    return EventModel.fromJson(
      snapshot.data() ?? <String, dynamic>{},
      id: snapshot.id,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'description': description,
      'hostId': hostId,
      'hostName': hostName,
      'price': price,
      'latitude': latitude,
      'longitude': longitude,
      'geohash': geohash,
      'position': <String, dynamic>{
        'geohash': geohash,
        'geopoint': GeoPoint(latitude, longitude),
      },
      'imageUrl': imageUrl,
      'participants': participants,
      'eventDate': eventDate != null ? Timestamp.fromDate(eventDate!) : null,
      'category': category.name,
      'maxAttendees': maxAttendees,
    };
  }
}
