import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/brand.dart';
import '../core/ui.dart';
import '../core/wassel_data.dart';

class InboxNotification {
  const InboxNotification(this.id, this.title, this.body, this.kind, this.read);
  final String id;
  final String title;
  final String body;
  final String kind;
  final bool read;
}

class NotificationCenter extends ChangeNotifier with WidgetsBindingObserver {
  NotificationCenter(this.api, {required this.open, required this.announce});

  final WasselData api;
  final VoidCallback open;
  final void Function(String) announce;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Timer? _timer;
  var items = <InboxNotification>[];
  bool loading = true;
  bool enabled = false;
  bool _askedPermission = false;
  bool _disposed = false;
  bool _refreshing = false;
  int _revision = 0;

  int get unread => items.where((item) => !item.read).length;
  bool get supportsPush => api.supportsAndroidPush;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    unawaited(refresh());
    _timer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => unawaited(refresh()),
    );
    if (supportsPush) unawaited(_startPush());
  }

  Future<void> _startPush() async {
    try {
      final messaging = FirebaseMessaging.instance;
      _subscriptions.addAll([
        FirebaseMessaging.onMessage.listen((message) {
          if (_disposed) return;
          unawaited(refresh());
          final title = message.notification?.title;
          if (title != null && title.isNotEmpty) announce(title);
        }),
        FirebaseMessaging.onMessageOpenedApp.listen((_) {
          if (!_disposed) open();
        }),
        // ignore: deprecated_member_use
        messaging.onTokenRefresh.listen((token) {
          if (!_disposed && enabled) unawaited(_refreshDevice(token));
        }),
      ]);
      await _syncPush();
      final initial = await messaging.getInitialMessage();
      if (initial != null && !_disposed) open();
    } catch (_) {
      // The inbox also works on devices without a registered push token.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(refresh());
    if (supportsPush) unawaited(_syncPush());
  }

  Future<void> _syncPush() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final permissions = await messaging.getNotificationSettings();
      if (_disposed) return;
      enabled =
          permissions.authorizationStatus == AuthorizationStatus.authorized;
      notifyListeners();
      if (enabled) await _registerDevice(messaging);
    } catch (_) {
      // The next resume retries registration if Firebase is temporarily unavailable.
    }
  }

  Future<void> _registerDevice(FirebaseMessaging messaging) async {
    await messaging.setAutoInitEnabled(true);
    // Use the registration token required by the server’s multicast API.
    // ignore: deprecated_member_use
    final token = await messaging.getToken();
    if (!_disposed && token != null) {
      await api.registerNotificationDevice(token);
    }
  }

  Future<void> _refreshDevice(String token) async {
    try {
      await api.registerNotificationDevice(token);
    } catch (_) {
      // Retry registration when the signed-in session or app resumes.
    }
  }

  Future<void> enable() async {
    final messaging = FirebaseMessaging.instance;
    final alreadyAsked = _askedPermission;
    _askedPermission = true;
    final settings = await messaging.requestPermission();
    if (_disposed) return;
    enabled = settings.authorizationStatus == AuthorizationStatus.authorized;
    notifyListeners();
    if (enabled) {
      await _registerDevice(messaging);
    } else if (alreadyAsked) {
      await const MethodChannel('wassel/notifications')
          .invokeMethod<void>('openSettings');
    }
  }

  Future<void> refresh() async {
    if (_disposed || _refreshing) return;
    _refreshing = true;
    final revision = _revision;
    try {
      final response = await api.call('GET', 'notifications');
      if (_disposed || revision != _revision) return;
      items = [
        for (final item in response['items'] as List? ?? const [])
          InboxNotification(
            item['id'],
            item['title'],
            item['body'],
            item['kind'],
            item['read'] == true,
          ),
      ];
    } catch (_) {
      // Keep any already loaded notifications available when offline.
    } finally {
      _refreshing = false;
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> markRead(Iterable<String> ids) async {
    final selected = ids.toSet();
    if (selected.isEmpty) return;
    await api.call('PATCH', 'notifications/read', {'ids': selected.toList()});
    if (_disposed) return;
    _revision++;
    items = items
        .map(
          (item) => selected.contains(item.id)
              ? InboxNotification(
                  item.id,
                  item.title,
                  item.body,
                  item.kind,
                  true,
                )
              : item,
        )
        .toList();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({
    required this.inbox,
    required this.openSection,
    super.key,
  });
  final NotificationCenter inbox;
  final void Function(String) openSection;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: inbox,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات'),
        actions: [
          if (inbox.unread > 0)
            IconButton(
              tooltip: 'تعليم الكل كمقروء',
              onPressed: () => action(
                context,
                () => inbox.markRead(
                  inbox.items
                      .where((item) => !item.read)
                      .map((item) => item.id),
                ),
              ),
              icon: const Icon(Icons.done_all_rounded),
            ),
        ],
      ),
      body: inbox.loading
          ? const Center(child: DeliveryMotion())
          : RefreshIndicator(
              onRefresh: inbox.refresh,
              child: ListView(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (inbox.supportsPush && !inbox.enabled)
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'فعّل التنبيهات لتوصلك تحديثات الطلبات والدعم.',
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: () => action(context, inbox.enable),
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            label: const Text('تفعيل الإشعارات'),
                          ),
                        ],
                      ),
                    ),
                  if (inbox.items.isEmpty)
                    const Empty(
                      'ما في إشعارات بعد',
                      icon: Icons.notifications_none_rounded,
                    ),
                  for (final item in inbox.items)
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(
                            item.kind == 'support'
                                ? Icons.support_agent_rounded
                                : Icons.receipt_long_rounded,
                          ),
                        ),
                        title: Text(
                          item.title,
                          style: TextStyle(
                            fontWeight: item.read
                                ? FontWeight.w500
                                : FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(item.body),
                        trailing: item.read ? null : const Badge(smallSize: 9),
                        onTap: () => action(context, () async {
                          if (!item.read) await inbox.markRead([item.id]);
                          if (!context.mounted) return;
                          Navigator.pop(context);
                          openSection(item.kind);
                        }),
                      ),
                    ),
                ],
              ),
            ),
    ),
  );
}
