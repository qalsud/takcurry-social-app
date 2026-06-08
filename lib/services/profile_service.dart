import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';

class ProfileService {
  ProfileService({FirebaseAuth? firebaseAuth})
      : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;

  User? get currentUser => _firebaseAuth.currentUser;

  /// Updates the user's display name in Firebase Auth
  Future<void> updateDisplayName(String newDisplayName) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw Exception('No user logged in');
    }

    if (newDisplayName.trim().isEmpty) {
      throw Exception('Display name cannot be empty');
    }

    await user.updateDisplayName(newDisplayName.trim());
    await user.reload();
  }

  /// Signs out the current user (clears both Firebase and Google sessions)
  Future<void> signOut() async {
    await AuthService().signOut();
  }
}
