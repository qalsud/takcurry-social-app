import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class ChatUnreadService {
  ChatUnreadService._();
  static final ChatUnreadService instance = ChatUnreadService._();

  final ValueNotifier<int> unreadCount = ValueNotifier(0);
  StreamSubscription<QuerySnapshot>? _subscription;

  void start() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    _subscription = FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: uid)
        .snapshots()
        .listen((snapshot) {
      int count = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final lastMessageTime = data['lastMessageTime'] as Timestamp?;
        if (lastMessageTime == null) continue;
        final reads = data['reads'] as Map<String, dynamic>? ?? {};
        final lastReadAt = reads[uid] as Timestamp?;
        if (lastReadAt == null ||
            lastMessageTime.toDate().isAfter(lastReadAt.toDate())) {
          count++;
        }
      }
      unreadCount.value = count;
    });
  }

  void dispose() {
    _subscription?.cancel();
    unreadCount.dispose();
  }
}
