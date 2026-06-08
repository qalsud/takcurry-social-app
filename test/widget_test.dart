import 'package:flutter_test/flutter_test.dart';
import 'package:takcurry/models/event_category.dart';
import 'package:takcurry/models/event_model.dart';

void main() {
  test('EventModel serializes core event fields', () {
    const event = EventModel(
      id: 'event-1',
      title: 'Banana leaf dinner',
      description: 'A neighborhood dinner meetup.',
      hostId: 'host-1',
      hostName: 'Asha',
      price: 18,
      latitude: 3.139,
      longitude: 101.6869,
      geohash: 'w283f',
      participants: [],
    );

    final json = event.toJson();
    final parsed = EventModel.fromJson(json);

    expect(parsed.id, event.id);
    expect(parsed.title, event.title);
    expect(parsed.price, event.price);
    expect(parsed.latitude, event.latitude);
    expect(parsed.longitude, event.longitude);
    expect(parsed.geohash, event.geohash);
    expect(parsed.participants, isEmpty);
    expect(parsed.eventDate, isNull);
  });

  test('EventModel round-trips eventDate', () {
    final date = DateTime(2026, 6, 15, 19, 30);
    final event = EventModel(
      id: 'event-2',
      title: 'Weekend BBQ',
      description: 'Backyard grill party.',
      hostId: 'host-2',
      hostName: 'Ben',
      price: 25,
      latitude: 3.14,
      longitude: 101.69,
      geohash: 'w284g',
      participants: [{'uid': 'u1', 'name': 'Alice'}],
      eventDate: date,
    );

    final json = event.toJson();
    final parsed = EventModel.fromJson(json);

    expect(parsed.id, event.id);
    expect(parsed.eventDate, isNotNull);
    expect(parsed.eventDate!.toLocal().year, date.year);
    expect(parsed.eventDate!.toLocal().month, date.month);
    expect(parsed.eventDate!.toLocal().day, date.day);
    expect(parsed.eventDate!.toLocal().hour, date.hour);
    expect(parsed.eventDate!.toLocal().minute, date.minute);
  });

  test('EventModel.fromJson accepts missing eventDate', () {
    final json = <String, dynamic>{
      'id': 'event-3',
      'title': 'Late notice',
      'description': 'Short notice event.',
      'hostId': 'host-3',
      'hostName': 'Chloe',
      'price': 0,
      'latitude': 3.15,
      'longitude': 101.70,
      'geohash': 'w285h',
      'participants': [],
    };

    final parsed = EventModel.fromJson(json);
    expect(parsed.eventDate, isNull);
    expect(parsed.price, 0);
  });

  test('EventModel category defaults to other when missing', () {
    final json = <String, dynamic>{
      'id': 'event-4',
      'title': 'No category',
      'description': 'Should default.',
      'hostId': 'host-4',
      'hostName': 'Diana',
      'price': 5,
      'latitude': 3.16,
      'longitude': 101.71,
      'geohash': 'w286i',
      'participants': [],
    };

    final parsed = EventModel.fromJson(json);
    expect(parsed.category, EventCategory.other);
  });

  test('EventModel round-trips category and maxAttendees', () {
    final event = EventModel(
      id: 'event-5',
      title: 'Football match',
      description: '5-a-side at the park.',
      hostId: 'host-5',
      hostName: 'Eve',
      price: 10,
      latitude: 3.17,
      longitude: 101.72,
      geohash: 'w287j',
      participants: [],
      category: EventCategory.sports,
      maxAttendees: 10,
    );

    final json = event.toJson();
    final parsed = EventModel.fromJson(json);

    expect(parsed.category, EventCategory.sports);
    expect(parsed.maxAttendees, 10);
  });

  test('EventModel maxAttendees null when absent', () {
    const event = EventModel(
      id: 'event-6',
      title: 'Open house',
      description: 'Everyone welcome.',
      hostId: 'host-6',
      hostName: 'Frank',
      price: 0,
      latitude: 3.18,
      longitude: 101.73,
      geohash: 'w288k',
      participants: [],
    );

    final json = event.toJson();
    final parsed = EventModel.fromJson(json);

    expect(parsed.maxAttendees, isNull);
  });
}
