import 'package:firebase_analytics/firebase_analytics.dart';

class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  Future<void> logLogin({required String method}) async {
    await _analytics.logLogin(loginMethod: method);
  }

  Future<void> logRegister() async {
    await _analytics.logSignUp(signUpMethod: 'email');
  }

  Future<void> logEventCreated({
    required String eventId,
    required String category,
  }) async {
    await _analytics.logEvent(
      name: 'event_created',
      parameters: {'event_id': eventId, 'category': category},
    );
  }

  Future<void> logPaymentSuccess({
    required String eventId,
    required double amount,
  }) async {
    await _analytics.logPurchase(
      currency: 'MYR',
      value: amount,
      items: [
        AnalyticsEventItem(
          itemId: eventId,
          itemName: 'event_entry',
        ),
      ],
    );
  }

  Future<void> logChatOpened({required String eventId}) async {
    await _analytics.logEvent(
      name: 'chat_opened',
      parameters: {'event_id': eventId},
    );
  }
}
