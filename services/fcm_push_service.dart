import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String _messageChannelId = 'cine_connect_messages';
const String _messageChannelName = 'Messages';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Android background delivery is handled by the native Firebase SDK.
  // Initialize Firebase here for any background Dart work added in future.
  await Firebase.initializeApp();
}

class FcmPushService {
  FcmPushService._();

  static final FcmPushService instance = FcmPushService._();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<AuthState>? _authSubscription;
  String? _knownUserId;
  bool _initialized = false;
  String? _activeConversationUserId;

  /// Marks the peer whose conversation is currently open in the foreground.
  void setActiveConversation(String userId) {
    if (userId.isNotEmpty) _activeConversationUserId = userId;
  }

  /// Clears the active conversation only when the closing sheet owns it.
  void clearActiveConversation(String userId) {
    if (_activeConversationUserId == userId) {
      _activeConversationUserId = null;
    }
  }

  Future<void> initialize() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    _initialized = true;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initializationSettings = InitializationSettings(
        android: androidSettings,
      );
      await _localNotifications.initialize(initializationSettings);

      const channel = AndroidNotificationChannel(
        _messageChannelId,
        _messageChannelName,
        description: 'Notifications for new Cine Connect messages.',
        importance: Importance.max,
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        _showForegroundNotification,
      );
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleNotificationOpen,
      );
      _tokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen(
        (token) => _saveToken(token),
      );

      final client = Supabase.instance.client;
      _knownUserId = client.auth.currentUser?.id;
      if (_knownUserId != null) {
        await _registerCurrentToken();
      }
      _authSubscription = client.auth.onAuthStateChange.listen((state) async {
        final newUserId = state.session?.user.id;
        final previousUserId = _knownUserId;
        if (previousUserId != null && previousUserId != newUserId) {
          await _deleteTokenForUser(previousUserId);
        }
        _knownUserId = newUserId;
        if (newUserId != null) await _registerCurrentToken();
      });

      final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) _handleNotificationOpen(initialMessage);
      debugPrint('CINE_CONNECT_FCM=INITIALIZED');
    } catch (error) {
      _initialized = false;
      debugPrint('CINE_CONNECT_FCM_INIT_FAILED=${error.runtimeType}: $error');
    }
  }

  Future<void> _registerCurrentToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) await _saveToken(token);
    } catch (error) {
      debugPrint('CINE_CONNECT_FCM_TOKEN_FAILED=${error.runtimeType}');
    }
  }

  Future<void> _saveToken(String token) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null || token.isEmpty) return;
    try {
      await client.from('user_device_tokens').upsert(
        {
          'user_id': userId,
          'fcm_token': token,
          'platform': 'android',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'fcm_token',
      );
      _knownUserId = userId;
      debugPrint('CINE_CONNECT_FCM_TOKEN=REGISTERED');
    } catch (error) {
      debugPrint('CINE_CONNECT_FCM_TOKEN_SAVE_FAILED=${error.runtimeType}');
    }
  }

  Future<void> unregisterCurrentDevice() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _deleteTokenForUser(userId, token: token);
    } catch (error) {
      debugPrint('CINE_CONNECT_FCM_TOKEN_DELETE_FAILED=${error.runtimeType}');
    }
    _knownUserId = null;
  }

  Future<void> _deleteTokenForUser(String userId, {String? token}) async {
    try {
      var query = Supabase.instance.client
          .from('user_device_tokens')
          .delete()
          .eq('user_id', userId);
      if (token != null) query = query.eq('fcm_token', token);
      await query;
    } catch (error) {
      debugPrint('CINE_CONNECT_FCM_UNREGISTER_FAILED=${error.runtimeType}');
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    // FCM onMessage is delivered while the app is in the foreground. Suppress
    // only the notification for the peer whose chat is currently open; all
    // other conversations continue to show their normal foreground alert.
    final data = message.data;
    final senderId = data['sender_id']?.toString();
    if (data['type'] == 'message' &&
        senderId != null &&
        senderId.isNotEmpty &&
        senderId == _activeConversationUserId) {
      debugPrint('CINE_CONNECT_FCM_SUPPRESSED_ACTIVE_CHAT=$senderId');
      return;
    }

    final notification = message.notification;
    if (notification == null) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _messageChannelId,
        _messageChannelName,
        channelDescription: 'Notifications for new Cine Connect messages.',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );
    await _localNotifications.show(
      message.hashCode,
      notification.title ?? 'Cine Connect',
      notification.body ?? 'You have a new message.',
      details,
      payload: message.data['message_id']?.toString(),
    );
  }

  void _handleNotificationOpen(RemoteMessage message) {
    // The system opens Cine Connect when a notification is tapped. The message
    // identifier is retained in the payload for wiring to the inbox navigator.
    debugPrint(
      'CINE_CONNECT_NOTIFICATION_OPENED=${message.data['message_id'] ?? ''}',
    );
  }

  Future<void> dispose() async {
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _tokenSubscription?.cancel();
    await _authSubscription?.cancel();
  }
}
