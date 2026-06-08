import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/event_category.dart';
import '../models/event_model.dart';

class EventSearchService {
  EventSearchService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _eventsCollection =>
      _firestore.collection('events');

  Stream<QuerySnapshot<Map<String, dynamic>>> _baseQuery({
    List<String>? keywords,
    String? category,
  }) {
    Query<Map<String, dynamic>> query = _eventsCollection;

    if (keywords != null && keywords.isNotEmpty) {
      query = query.where('searchKeywords', arrayContainsAny: keywords);
    }
    if (category != null) {
      query = query.where('category', isEqualTo: category);
    }

    return query.snapshots();
  }

  Stream<List<EventModel>> search({
    List<String>? keywords,
    EventCategory? category,
  }) {
    return _baseQuery(
      keywords: keywords,
      category: category?.name,
    ).map((snapshot) => snapshot.docs
        .map((doc) => EventModel.fromFirestore(doc))
        .toList(growable: false));
  }

  static List<String> tokenize(String input) {
    return input
        .toLowerCase()
        .split(RegExp(r'[\s,.\-!?]+'))
        .where((t) => t.length >= 2)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
  }
}
