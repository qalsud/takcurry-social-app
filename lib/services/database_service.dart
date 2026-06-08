import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';
import 'package:rxdart/rxdart.dart';

import '../models/event_category.dart';
import '../models/event_model.dart';

class DatabaseService {
  DatabaseService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _eventsCollection =>
      _firestore.collection('events');

  Future<void> saveEvent({
    required String title,
    required String description,
    required String hostId,
    required String hostName,
    required double price,
    required double latitude,
    required double longitude,
    DateTime? eventDateTime,
    String? imageUrl,
    EventCategory category = EventCategory.other,
    int? maxAttendees,
  }) async {
    final document = _eventsCollection.doc();
    final geoFirePoint = GeoFirePoint(GeoPoint(latitude, longitude));

    final data = <String, dynamic>{
      'id': document.id,
      'title': title.trim(),
      'description': description.trim(),
      'hostId': hostId,
      'hostName': hostName.trim(),
      'price': price,
      'latitude': latitude,
      'longitude': longitude,
      'geohash': geoFirePoint.geohash,
      'position': geoFirePoint.data,
      'createdAt': FieldValue.serverTimestamp(),
      'participants': [],
      'participantUids': [],
      'imageUrl': imageUrl,
      'category': category.name,
      'searchKeywords': _tokenize(title) + _tokenize(hostName),
    };
    if (maxAttendees != null) {
      data['maxAttendees'] = maxAttendees;
    }
    if (eventDateTime != null) {
      data['eventDate'] = Timestamp.fromDate(eventDateTime);
    }
    await document.set(data);
  }

  Future<void> updateEvent({
    required String eventId,
    required String title,
    required String description,
    required double price,
    required int? maxAttendees,
    required EventCategory category,
    DateTime? eventDateTime,
  }) async {
    final data = <String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'price': price,
      'category': category.name,
      'searchKeywords': _tokenize(title) + _tokenize(description),
    };
    if (maxAttendees != null) {
      data['maxAttendees'] = maxAttendees;
    } else {
      data['maxAttendees'] = FieldValue.delete();
    }
    if (eventDateTime != null) {
      data['eventDate'] = Timestamp.fromDate(eventDateTime);
    } else {
      data['eventDate'] = FieldValue.delete();
    }
    await _eventsCollection.doc(eventId).update(data);
  }

  /// Adds a participant with a capacity check (client-side guard).
  Future<void> joinEvent(String eventId, String uid, String displayName) async {
    final docRef = _eventsCollection.doc(eventId);
    await _firestore.runTransaction((txn) async {
      final snapshot = await txn.get(docRef);
      if (!snapshot.exists) throw Exception('Event not found');

      final data = snapshot.data()!;
      final currentCount = (data['participants'] as List?)?.length ?? 0;
      final maxAttendees = data['maxAttendees'] as int?;

      if (maxAttendees != null && currentCount >= maxAttendees) {
        throw Exception('Event is full');
      }

      txn.update(docRef, {
        'participants': FieldValue.arrayUnion([
          {'uid': uid, 'name': displayName},
        ]),
        'participantUids': FieldValue.arrayUnion([uid]),
      });
    });
  }

  Future<void> leaveEvent(String eventId, String uid, String displayName) async {
    final docRef = _eventsCollection.doc(eventId);
    await docRef.update({
      'participants': FieldValue.arrayRemove([
        {'uid': uid, 'name': displayName},
      ]),
      'participantUids': FieldValue.arrayRemove([uid]),
    });
  }

  Stream<List<EventModel>> myEventsStream(String uid) {
    return _eventsCollection
        .where('participantUids', arrayContains: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => EventModel.fromFirestore(doc))
            .toList(growable: false))
        .map((events) {
          events.sort((a, b) {
            if (a.eventDate == null && b.eventDate == null) return 0;
            if (a.eventDate == null) return 1;
            if (b.eventDate == null) return -1;
            return b.eventDate!.compareTo(a.eventDate!);
          });
          return events;
        });
  }

  Stream<List<EventModel>> hostedEventsStream(String uid) {
    return _eventsCollection
        .where('hostId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => EventModel.fromFirestore(doc))
            .toList(growable: false))
        .map((events) {
          events.sort((a, b) {
            if (a.eventDate == null && b.eventDate == null) return 0;
            if (a.eventDate == null) return 1;
            if (b.eventDate == null) return -1;
            return b.eventDate!.compareTo(a.eventDate!);
          });
          return events;
        });
  }

  Stream<List<EventModel>> nearbyEventsStream({
    required Stream<GeoPoint> centerStream,
    double radiusInKm = 20000,
  }) {
    final geoCollection = GeoCollectionReference<Map<String, dynamic>>(
      _eventsCollection,
    );

    return centerStream.distinct((previous, next) {
      final movedMeters = _distanceBetweenInMeters(previous, next);
      return movedMeters < 25;
    }).switchMap((center) {
      return geoCollection.subscribeWithin(
        center: GeoFirePoint(center),
        radiusInKm: radiusInKm,
        field: 'position',
        geopointFrom: (data) {
          final position = data['position'];
          if (position is Map<String, dynamic>) {
            final geopoint = position['geopoint'];
            if (geopoint is GeoPoint) {
              return geopoint;
            }
          }
          return GeoPoint(
            (data['latitude'] as num?)?.toDouble() ?? 0,
            (data['longitude'] as num?)?.toDouble() ?? 0,
          );
        },
      );
    }).map(
      (snapshots) => snapshots
          .map((snapshot) => EventModel.fromFirestore(snapshot))
          .toList(growable: false),
    );
  }

  static List<String> _tokenize(String input) {
    return input
        .toLowerCase()
        .split(RegExp(r'[\s,.\-!?]+'))
        .where((t) => t.length >= 2)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
  }

  double _distanceBetweenInMeters(GeoPoint previous, GeoPoint next) {
    const metersPerLatitudeDegree = 111320.0;
    final latitudeDelta = (previous.latitude - next.latitude).abs();
    final longitudeDelta = (previous.longitude - next.longitude).abs();
    final latitudeMeters = latitudeDelta * metersPerLatitudeDegree;
    final longitudeMeters = longitudeDelta *
        metersPerLatitudeDegree *
        (previous.latitude.abs() / 90).clamp(0.2, 1.0);
    return latitudeMeters + longitudeMeters;
  }
}
