import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'analytics_service.dart';

class AuthService {
  AuthService({FirebaseAuth? firebaseAuth, GoogleSignIn? googleSignIn})
      : _auth = firebaseAuth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn();

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;

  User? get currentUser => _auth.currentUser;

  Future<UserCredential> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw Exception(_firebaseAuthMessage(error, 'register account'));
    } catch (error) {
      throw Exception('Unexpected registration failure: $error');
    }
  }

  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      AnalyticsService.instance.logLogin(method: 'email');
      return cred;
    } on FirebaseAuthException catch (error) {
      throw Exception(_firebaseAuthMessage(error, 'sign in'));
    } catch (error) {
      throw Exception('Unexpected sign-in failure: $error');
    }
  }

  Future<UserCredential> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw Exception('Google sign-in was cancelled before authentication.');
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCred = await _auth.signInWithCredential(credential);
      AnalyticsService.instance.logLogin(method: 'google');
      return userCred;
    } on FirebaseAuthException catch (error) {
      throw Exception(_firebaseAuthMessage(error, 'sign in with Google'));
    } catch (error) {
      throw Exception('Google sign-in failure: $error');
    }
  }

  Future<void> signOut() async {
    try {
      await Future.wait(<Future<void>>[
        _googleSignIn.signOut(),
        _auth.signOut(),
      ]);
    } on FirebaseAuthException catch (error) {
      throw Exception(_firebaseAuthMessage(error, 'sign out'));
    } catch (error) {
      throw Exception('Unexpected sign-out failure: $error');
    }
  }

  String _firebaseAuthMessage(FirebaseAuthException error, String action) {
    final message = error.message?.trim();
    return 'Firebase Auth failed to $action. '
        'Code: ${error.code}. '
        'Message: ${message == null || message.isEmpty ? 'No message supplied.' : message}';
  }
}
