import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';

import '../core/icons.dart';
import '../core/roles.dart';
import 'market_forms.dart';

import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import '../core/brand.dart';
import '../core/config.dart';
import '../core/ui.dart';
import '../core/wassel_data.dart';
import 'account.dart';
import 'location.dart';
import 'notifications.dart';
import 'photos.dart';
import 'identity.dart';
import 'tracking.dart';

List<Json> list(dynamic value) => (value as List? ?? []).cast<Json>();
LatLng coords(Json r) =>
    LatLng((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble());

class Market extends StatefulWidget {
  const Market(this.api, this.user, {super.key});
  final WasselData api;
  final Entry user;
  @override
  State<Market> createState() => _MarketState();
}

class _MarketState extends State<Market> with WidgetsBindingObserver {
  String get role => widget.user.value('role');

  late final inbox = NotificationCenter(
    widget.api,
    open: showInbox,
    announce: (s) {
      if (mounted) {
        message(context, s);
        refresh();
      }
    },
  );
  Json? data;
  String? error;
  bool busy = false;
  int tab = 0, sequence = 0;
  LatLng? here;
  Timer? timer, courierTimer;
  bool locationInFlight = false;
  StreamSubscription<Position>? tripLocations;
  bool startingTripLocations = false;
  String? locationError;
  bool foreground = true;
  Json? deliveryQuote;
  bool delivery = true;
  bool get verifiedCustomer =>
      widget.user.value('identityStatus') == 'approved';
  bool get courierOnline => widget.user.data['online'] == true;
  bool get courierActive => widget.user.value('activeOrder').isNotEmpty;
  String? selected, merchantCategory;
  String categoryFilter = '';
  List<Json> get categories => list(data?['categories']);

  Map<String, int> cart = {};
  String key = const Uuid().v4();
  List<(String, String)> get tabs => [
    if (role == 'customer') ...[('menu', 'الرئيسية'), ('pin', 'قريبة')],
    if (role == 'restaurant') ('shop', 'متجري'),
    if (role == 'admin') ('list', 'الحسابات'),
    ('receipt', 'الطلبات'),
    ('wallet', 'المحفظة'),
    ('user', 'حسابي'),
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (role == 'driver') {
      courierTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        syncTripTracking();
        updateCourierLocation();
      });
      syncTripTracking();
      updateCourierLocation();
    }
    inbox.start();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!busy && tab != tabs.length - 1) refresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    courierTimer?.cancel();
    tripLocations?.cancel();
    timer?.cancel();
    search.dispose();
    inbox.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground && role == 'driver') {
      syncTripTracking();
      updateCourierLocation();
    }
  }

  @override
  void didUpdateWidget(covariant Market oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (role == 'driver' &&
        oldWidget.user.value('activeOrder') !=
            widget.user.value('activeOrder')) {
      syncTripTracking();
    }
  }

  Future<void> syncTripTracking() async {
    if (!courierActive) {
      await tripLocations?.cancel();
      tripLocations = null;
      return;
    }
    if (!WasselConfig.android ||
        !foreground ||
        tripLocations != null ||
        startingTripLocations) {
      return;
    }
    startingTripLocations = true;
    try {
      await requireLocationPermission(ask: false);
      if (!mounted || !foreground || !courierActive || tripLocations != null) {
        return;
      }
      tripLocations =
          Geolocator.getPositionStream(
            locationSettings: AndroidSettings(
              accuracy: LocationAccuracy.high,
              intervalDuration: const Duration(seconds: 15),
              maxUpdateAge: const Duration(seconds: 10),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'Wassel • طلب توصيل نشط',
                notificationText: 'يتم تحديث موقعك أثناء التوصيل',
                enableWakeLock: true,
              ),
            ),
          ).listen(
            (position) => postCourierPosition(position),
            onError: (Object error) {
              tripLocations?.cancel();
              tripLocations = null;
              if (mounted) setState(() => locationError = describeError(error));
            },
          );
    } catch (error) {
      if (mounted) setState(() => locationError = describeError(error));
    } finally {
      startingTripLocations = false;
    }
  }

  Future<void> postCourierPosition(Position position) async {
    if (!mounted || (!courierOnline && !courierActive)) return;
    try {
      await sendCourierPosition(position);
    } catch (error) {
      if (mounted) setState(() => locationError = describeError(error));
    }
  }

  Future<void> sendCourierPosition(Position position) async {
    await widget.api.call('POST', 'market/location', {
      'lat': position.latitude,
      'lng': position.longitude,
    });
    if (mounted && locationError != null) setState(() => locationError = null);
  }

  Future<void> requireLocationPermission({required bool ask}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const WasselException('فعّل خدمة الموقع');
    }
    var permission = await Geolocator.checkPermission();
    if (ask && permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      throw const WasselException('اسمح بالوصول إلى الموقع من إعدادات الجهاز');
    }
  }

  Future<void> updateCourierLocation({bool enabling = false}) async {
    if (locationInFlight ||
        !foreground ||
        (!enabling &&
            (tripLocations != null || (!courierOnline && !courierActive)))) {
      return;
    }
    locationInFlight = true;
    try {
      await requireLocationPermission(ask: enabling);
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted || !foreground) return;
      if (enabling) {
        await widget.api.call('PATCH', 'profile/driver', {'online': true});
      }
      await sendCourierPosition(p);
    } catch (error) {
      if (mounted) setState(() => locationError = describeError(error));
    } finally {
      locationInFlight = false;
    }
  }

  Future<void> getDeliveryQuote(Json restaurant) async {
    final point = await Navigator.push<DeliveryPoint>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            LocationPage(initial: here == null ? null : DeliveryPoint(here!)),
      ),
    );
    if (point == null || !mounted) return;
    setState(() {
      busy = true;
      deliveryQuote = null;
    });
    await action(context, () async {
      final result = await widget.api.call('POST', 'market/delivery-quote', {
        'shop': restaurant['id'],
        ...point.fields,
      });
      if (mounted && selected == restaurant['id']) {
        setState(
          () => deliveryQuote = {...result, 'destination': point.fields},
        );
      }
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> refresh() async {
    final ticket = ++sequence;
    try {
      final result = await widget.api.call('GET', 'market');
      if (mounted && ticket == sequence) {
        setState(() {
          data = result;
          error = null;
        });
      }
    } catch (e) {
      if (mounted && ticket == sequence) {
        setState(() => error = describeError(e));
      }
    }
  }

  Future<void> send(String path, Json body, {VoidCallback? done}) async {
    if (!mounted || busy) return;
    setState(() => busy = true);
    await action(context, () async {
      await widget.api.call('POST', 'market/$path', body);
      if (!mounted) return;
      setState(() {
        done?.call();
      });
      await refresh();
    }, success: 'تمت العملية بنجاح');
    if (mounted) setState(() => busy = false);
  }

  void showInbox() {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationsPage(
          inbox: inbox,
          openSection: (kind) {
            if (kind == 'support') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => role == 'admin'
                      ? InboxPage(widget.api)
                      : ChatPage(widget.api, widget.user.id),
                ),
              );
              return;
            }
            setState(() {
              tab = kind == 'account' ? tabs.length - 1 : tabs.length - 3;
              selected = null;
            });
            refresh();
          },
        ),
      ),
    );
  }

  Widget hero(String title, String note, {String? icon}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(23),
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      gradient: brandGradient,
      borderRadius: BorderRadius.circular(26),
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        if (icon != null)
          Positioned(
            left: 2,
            top: 0,
            child: Transform.rotate(
              angle: -.25,
              child: LineIcon(
                icon,
                color: Colors.white.withValues(alpha: .08),
                size: 93,
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) LineIcon(icon, color: gold, size: 26),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 26,
                color: brandCream,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (note.isNotEmpty)
              Text(note, style: const TextStyle(color: gold, fontSize: 16)),
          ],
        ),
      ],
    ),
  );
  Widget button(String label, VoidCallback press) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: FilledButton(onPressed: busy ? null : press, child: Text(label)),
  );
  Widget page(List<Widget> children) => RefreshIndicator(
    onRefresh: refresh,
    child: ListView(
      key: ValueKey('$tab-$selected'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 26),
      children: children,
    ),
  );

  Widget panel(String icon, String title, List<Widget> children, {Key? key}) =>
      Panel(
        key: key,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [heading(icon, title), ...children],
        ),
      );

  Widget heading(String icon, String title) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: gold.withValues(alpha: .19),
        ),
        child: LineIcon(
          icon,
          color: Theme.of(context).colorScheme.primary,
          size: 21,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
    ],
  );

  Widget metric(String label, String value) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      Flexible(
        child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    ],
  );

  void switchTab(int i) {
    setState(() {
      tab = i;
      selected = null;
    });
    refresh();
    if (tabs[i].$1 == 'pin' && here == null) locate();
  }

  @override
  Widget build(BuildContext context) {
    final section = tabs[tab].$2;
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => selected = null);
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 72,
          titleSpacing: 16,
          title: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/wassel-icon.png', width: 42),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tab == 0 && role == 'customer' ? 'وصّل' : section,
                      style: const TextStyle(height: 1.35),
                    ),
                    Text(
                      '${roles[role]}  •  ${widget.user.value('name')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: ListenableBuilder(
                listenable: inbox,
                builder: (_, _) => IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    backgroundColor: navy.withValues(alpha: .1),
                    foregroundColor: navy,
                  ),
                  tooltip: 'الإشعارات',
                  onPressed: showInbox,
                  icon: Badge(
                    isLabelVisible: inbox.unread > 0,
                    child: const LineIcon('bell', color: navy),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          height: 72,
          selectedIndex: tab,
          onDestinationSelected: switchTab,
          destinations: [
            for (final t in tabs)
              NavigationDestination(
                icon: LineIcon(t.$1, color: colors.onSurfaceVariant),
                selectedIcon: LineIcon(t.$1, color: navy),
                label: t.$2,
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  if (busy) const LinearProgressIndicator(),
                  if (error != null)
                    TextButton(
                      onPressed: refresh,
                      child: Text('$error • إعادة المحاولة'),
                    ),
                  Expanded(
                    child: section == 'حسابي'
                        ? AccountPage(widget.api, widget.user)
                        : data == null
                        ? error == null
                              ? const Center(child: CircularProgressIndicator())
                              : const Empty('تعذر تحميل البيانات')
                        : switch (section) {
                            'الحسابات' => admin(),
                            'الطلبات' => orders(),
                            'المحفظة' => wallet(),
                            'متجري' => merchant(),
                            _ => discover(section == 'قريبة'),
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> locate() => action(context, () async {
    if (await Geolocator.checkPermission() == LocationPermission.denied) {
      await Geolocator.requestPermission();
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        timeLimit: Duration(seconds: 15),
      ),
    );
    if (mounted) setState(() => here = LatLng(p.latitude, p.longitude));
  });
  void choose(Json r) {
    if (r['open'] != true) {
      message(context, 'المتجر مغلق حاليًا');
      return;
    }
    setState(() {
      selected = r['id'];
      if (cartShop != selected) {
        deliveryQuote = null;
        delivery = true;
        cart.clear();
        cartShop = selected;
      }
      key = const Uuid().v4();
    });
  }

  String cuisine(Json shop) {
    if ((shop['category'] ?? 'food') != 'food') return 'shop';
    final words = '${shop["name"]} ${shop["description"]}'.toLowerCase();
    for (final entry in const {
      'grill': ['مشاوي', 'كباب', 'فحم', 'grill'],
      'burger': ['برغر', 'برجر', 'سناك', 'burger'],
      'pizza': ['بيتزا', 'pizza'],
      'bread': ['فرن', 'معجنات', 'مناقيش', 'مخبز', 'فطائر'],
    }.entries) {
      if (entry.value.any(words.contains)) return entry.key;
    }
    return 'shop';
  }

  Widget discover(bool nearby) {
    final shops = list(data!['shops']).toList();
    final r = shops.where((e) => e['id'] == selected).firstOrNull;
    if (r != null) return menu(r);
    final query = search.text.trim().toLowerCase().replaceFirst(
      RegExp(r'^@'),
      '',
    );
    final categoryNames = {
      for (final category in categories) category['id']: category['name'],
    };
    final results = shops.where((s) {
      final category = s['category'] ?? 'food';
      return (categoryFilter.isEmpty || categoryFilter == category) &&
          [
            s['name'],
            s['username'],
            s['description'],
            categoryNames[category],
            for (final item in list(s['menu'])) item['name'],
          ].join(' ').toLowerCase().contains(query);
    });
    double km(Json r) =>
        Geolocator.distanceBetween(
          here!.latitude,
          here!.longitude,
          coords(r).latitude,
          coords(r).longitude,
        ) /
        1000;
    final positioned = results.where((s) => s['lat'] is num && s['lng'] is num);
    if (nearby && here != null) {
      shops.sort(
        (a, b) => (a['lat'] is num ? km(a) : double.infinity).compareTo(
          b['lat'] is num ? km(b) : double.infinity,
        ),
      );
    }
    return page([
      if (nearby) ...[
        button('تحديد موقعي', locate),
        if (here != null)
          SizedBox(
            height: 320,
            child: FlutterMap(
              key: ValueKey(here),
              options: MapOptions(initialCenter: here!, initialZoom: 13),
              children: [
                wasselTiles(),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: here!,
                      child: const Icon(Icons.my_location, color: Colors.blue),
                    ),
                    for (final s in positioned)
                      Marker(
                        point: coords(s),
                        width: 48,
                        height: 48,
                        child: IconButton.filled(
                          tooltip: s['name'],
                          onPressed: () => choose(s),
                          icon: const Icon(Icons.storefront),
                        ),
                      ),
                  ],
                ),
                mapAttribution(context),
              ],
            ),
          ),
      ],
      const SizedBox(height: 16),
      TextField(
        controller: search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          fillColor: Theme.of(context).colorScheme.surface,
          hintText: 'ابحث عن متجر أو منتج أو خدمة',
          prefixIcon: const Padding(
            padding: EdgeInsets.all(14),
            child: LineIcon('search'),
          ),
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'مسح البحث',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(search.clear),
                ),
        ),
      ),
      if (categories.isNotEmpty) ...[
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final category in [
              {'id': '', 'name': 'كل الخدمات'},
              ...categories,
            ])
              ChoiceChip(
                label: Text(category['name']),
                selected: categoryFilter == category['id'],
                onSelected: (_) =>
                    setState(() => categoryFilter = category['id']),
              ),
          ],
        ),
      ],
      const SizedBox(height: 20),
      heading('shop', nearby ? 'متاجر قريبة منك' : 'المتاجر والخدمات'),
      const SizedBox(height: 5),
      if (shops.isEmpty)
        const Empty('لا توجد متاجر بعد', icon: Icons.storefront_rounded)
      else if (results.isEmpty)
        Empty(
          query.isEmpty
              ? 'لا توجد متاجر في هالقسم حاليًا'
              : 'ما لقينا نتائج، جرّب اسمًا آخر',
          icon: Icons.search,
        ),
      for (final s in results)
        Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => choose(s),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                spacing: 12,
                children: [
                  Photo(
                    s['photo'] ?? '',
                    label: s['name'],
                    size: 62,
                    placeholder: ColoredBox(
                      color: s['open']
                          ? gold
                          : Theme.of(context).scaffoldBackgroundColor,
                      child: Center(
                        child: LineIcon(
                          cuisine(s),
                          size: 31,
                          color: s['open']
                              ? navy
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          s['name'],
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                        if ((s['description'] ?? '').isNotEmpty)
                          Text(
                            s['description'],
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        Wrap(
                          spacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 9,
                                  color: s['open']
                                      ? const Color(0xff29a56c)
                                      : Theme.of(context).colorScheme.error,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  s['open'] ? 'مفتوح' : 'مغلق',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              nearby &&
                                      here != null &&
                                      s['lat'] is num &&
                                      s['lng'] is num
                                  ? 'يبعد ${km(s).toStringAsFixed(1)} كم تقريبًا'
                                  : 'الأصناف • ${list(s["menu"]).length}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded),
                ],
              ),
            ),
          ),
        ),
    ]);
  }

  final search = TextEditingController();
  String? cartShop;

  Widget menu(Json r) {
    final dishes = list(r['menu']);
    final total = dishes.fold<int>(
      0,
      (sum, d) => sum + (d['price'] as int) * (cart[d['id']] ?? 0),
    );
    final quote = deliveryQuote;
    final fee = delivery ? (quote?['fee'] as int?) : 0;
    return page([
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => setState(() => selected = null),
          icon: const Icon(Icons.arrow_back),
          label: const Text('كل المتاجر'),
        ),
      ),
      if ((r['photo'] ?? '').isEmpty)
        hero(r['name'], r['description'] ?? '', icon: 'shop')
      else
        Panel(
          child: Row(
            spacing: 14,
            children: [
              Photo(r['photo'], label: r['name'], size: 84),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r['name'],
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 21,
                      ),
                    ),
                    Text(r['description'] ?? ''),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (r['username'] case final String handle)
        Text('@$handle', textDirection: TextDirection.ltr),
      if (!verifiedCustomer && dishes.isNotEmpty)
        panel('lock', 'وثّق هويتك للشراء', [
          button('حسابي • توثيق الهوية', () => switchTab(tabs.length - 1)),
        ]),
      if (dishes.isEmpty)
        const Empty(
          'لا توجد منتجات أو خدمات حاليًا',
          icon: Icons.restaurant_menu,
        ),
      for (final d in dishes)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    if ((d['photo'] ?? '').isNotEmpty)
                      Photo(d['photo'], label: d['name'], size: 68),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d['name'],
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            syp(d['price']),
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!verifiedCustomer)
                  const Icon(Icons.lock_outline)
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      for (final step in [1, 0, -1])
                        if (step == 0)
                          SizedBox(
                            width: 23,
                            child: Text(
                              '${cart[d["id"]] ?? 0}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        else
                          IconButton.filled(
                            tooltip: step == 1
                                ? 'إضافة ${d["name"]}'
                                : 'إنقاص ${d["name"]}',
                            style: IconButton.styleFrom(
                              backgroundColor: step == 1
                                  ? gold
                                  : Theme.of(context).scaffoldBackgroundColor,
                              foregroundColor: step == 1
                                  ? navy
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                            onPressed:
                                busy || (step < 0 && (cart[d['id']] ?? 0) == 0)
                                ? null
                                : () => setState(() {
                                    cart[d['id']] =
                                        ((cart[d['id']] ?? 0) + step)
                                            .clamp(0, 99)
                                            .toInt();
                                    key = const Uuid().v4();
                                  }),
                            icon: LineIcon(
                              step == 1 ? 'plus' : 'minus',
                              size: 20,
                            ),
                          ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      if (total > 0 && verifiedCustomer)
        panel('cart', 'ملخّص الطلب', [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: true,
                label: Text('مع توصيل'),
                icon: Icon(Icons.delivery_dining),
              ),
              ButtonSegment(
                value: false,
                label: Text('استلام من المتجر'),
                icon: Icon(Icons.storefront),
              ),
            ],
            selected: {delivery},
            onSelectionChanged: busy
                ? null
                : (value) => setState(() {
                    delivery = value.single;
                    key = const Uuid().v4();
                  }),
          ),
          if (delivery)
            button(
              quote == null
                  ? 'حدّد عنوانك واحسب الأجرة'
                  : 'غيّر موقع التوصيل أو حدّث الأجرة',
              () => getDeliveryQuote(r),
            ),
          if (delivery && quote != null) ...[
            RoadMap(
              key: ValueKey(quote['quoteId']),
              origin: coords(r),
              destination: mapPoint(quote['destination']),
              path: quote['route'] as List,
            ),
            metric(
              'المسافة عبر الطرق',
              '${(quote["meters"] / 1000).toStringAsFixed(2)} كم',
            ),
          ],
          metric('المنتجات والخدمات', syp(total)),
          if (fee != null) ...[
            metric('التوصيل', syp(fee)),
            metric('المجموع', syp(total + fee)),
          ],
          metric('رصيدك', syp(data!['balance'])),
          if (r['open'] != true)
            const Text('المتجر مغلق حاليًا')
          else if (widget.user.value('phone').isEmpty)
            OutlinedButton(
              onPressed: () => switchTab(tabs.length - 1),
              child: const Text('أضف رقم هاتفك من حسابي'),
            )
          else if (fee != null)
            InlineForm(
              fields: [
                if (delivery)
                  const Field(
                    'address',
                    'عنوان التوصيل بالتفصيل',
                    'pin',
                    limit: 240,
                  ),
              ],
              busy: busy,
              label: 'الدفع من المحفظة',
              submit: (form) async {
                if (!await confirm(context, 'تأكيد خصم ${syp(total + fee)}؟')) {
                  return;
                }
                await send(
                  'buy',
                  {
                    'key': key,
                    ...form,
                    'shop': r['id'],
                    'type': delivery ? 'delivery' : 'pickup',
                    if (delivery) 'quoteId': quote?['quoteId'],
                    'subtotal': total,
                    'fee': fee,
                    'items': [
                      for (final d in dishes)
                        if ((cart[d['id']] ?? 0) > 0)
                          {'id': d['id'], 'qty': cart[d['id']]},
                    ],
                  },
                  done: () {
                    cart.clear();
                    deliveryQuote = null;
                    selected = null;
                    tab = 2;
                  },
                );
              },
            ),
        ]),
    ]);
  }

  DeliveryPoint? point;
  String? editing;
  Widget merchant() {
    final shop = list(data!['shops']).firstOrNull;
    final savedLocation =
        shop != null && shop['lat'] is num && shop['lng'] is num
        ? DeliveryPoint(coords(shop))
        : null;
    final dishes = list(shop?['menu']);
    Widget dishForm([Json? dish]) => InlineForm(
      key: ValueKey(dish?['id'] ?? 'new-$dishRevision'),
      photoLabel: 'صورة المنتج أو الخدمة',
      photoUrl: dish?['photo'],
      fields: [
        Field(
          'name',
          'اسم المنتج أو الخدمة',
          'menu',
          initial: dish?['name'] ?? '',
          limit: 80,
        ),
        Field(
          'price',
          'السعر بالليرة السورية',
          'wallet',
          initial: dish?['price']?.toString() ?? '',
          kind: InputKind.amount,
        ),
      ],
      busy: busy,
      label: dish == null ? 'إضافة منتج أو خدمة' : 'حفظ التعديلات',
      submit: (form) => send(
        'dish',
        {'id': dish?['id'], ...form},
        done: () {
          if (dish == null) dishRevision++;
          editing = null;
        },
      ),
    );
    final details = InlineForm(
      key: ValueKey((shop?['photo'], shop?['username'])),
      photoLabel: 'صورة المتجر',
      photoUrl: shop?['photo'],
      fields: [
        Field(
          'name',
          'اسم المتجر',
          'shop',
          initial: shop?['name'] ?? '',
          limit: 70,
        ),
        Field(
          'description',
          'وصف المتجر',
          'note',
          initial: shop?['description'] ?? '',
          kind: InputKind.optional,
          limit: 160,
        ),
        if ((shop?['username'] ?? '').isEmpty)
          const Field(
            'username',
            'اسم مستخدم المتجر بالإنجليزية',
            'user',
            limit: 20,
          ),
      ],
      extra: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (categories.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: merchantCategory ?? shop?['category'] ?? 'food',
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'قسم المتجر'),
              items: [
                for (final category in categories)
                  DropdownMenuItem<String>(
                    value: category['id'],
                    child: Text(category['name']),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) => setState(() => merchantCategory = value),
            ),
          OutlinedButton.icon(
            icon: const LineIcon('pin'),
            label: Text(
              point != null
                  ? 'تم تحديد الموقع • تعديل'
                  : savedLocation != null
                  ? 'تعديل الموقع'
                  : 'تحديد الموقع على الخريطة',
            ),
            onPressed: busy
                ? null
                : () async {
                    final result = await Navigator.push<DeliveryPoint>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            LocationPage(initial: point ?? savedLocation),
                      ),
                    );
                    if (mounted && result != null) {
                      setState(() => point = result);
                    }
                  },
          ),
        ],
      ),
      busy: busy,
      label: 'حفظ بيانات المتجر',
      submit: (form) async {
        final location = point ?? savedLocation;
        if (location == null) {
          message(context, 'حدّد موقع المتجر على الخريطة');
          return;
        }
        await send('shop', {
          ...form,
          ...location.fields,
          'category': merchantCategory ?? shop?['category'] ?? 'food',
          'open': shop?['open'] ?? false,
        });
      },
    );
    return page([
      if (shop == null)
        panel('shop', 'جهّز متجرك', [details])
      else ...[
        panel('shop', shop['name'], [
          if ((shop['photo'] ?? '').isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Photo(shop['photo'], label: shop['name'], size: 74),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('استقبال الطلبات'),
            value: shop['open'] == true,
            onChanged: busy || savedLocation == null
                ? null
                : (v) => send('shop', {...shop, 'open': v}),
          ),
          if (shop['username'] case final String handle)
            metric('اسم المستخدم', '@$handle'),
          metric('عمولة وصّل', '${commission()}٪'),
          ExpansionTile(
            initiallyExpanded: savedLocation == null,
            maintainState: true,
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.symmetric(vertical: 14),
            leading: const LineIcon('edit'),
            title: const Text('بيانات المتجر وصورته وموقعه'),
            children: [details],
          ),
        ]),
        panel('plus', 'منتج أو خدمة جديدة', [dishForm()]),
        const SizedBox(height: 8),
        heading('menu', 'المنتجات والخدمات • ${dishes.length}'),
        if (dishes.isEmpty)
          const Empty(
            'أضف أول منتج أو خدمة ليظهر هنا',
            icon: Icons.restaurant_menu,
          ),
        for (final d in dishes)
          Card(
            key: ValueKey(d['id']),
            child: Column(
              children: [
                ListTile(
                  leading: (d['photo'] ?? '').isEmpty
                      ? null
                      : Photo(d['photo'], label: d['name'], size: 50),
                  title: Text(d['name']),
                  subtitle: Text(syp(d['price'])),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      IconButton(
                        tooltip: editing == d['id'] ? 'إلغاء' : 'تعديل',
                        icon: editing == d['id']
                            ? const Icon(Icons.close)
                            : const LineIcon('edit'),
                        onPressed: busy
                            ? null
                            : () => setState(
                                () => editing = editing == d['id']
                                    ? null
                                    : d['id'],
                              ),
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        icon: LineIcon(
                          'trash',
                          color: Theme.of(context).colorScheme.error,
                        ),
                        onPressed: busy
                            ? null
                            : () async {
                                if (await confirm(
                                  context,
                                  'حذف ${d["name"]}؟',
                                )) {
                                  await send('dish', {
                                    'id': d['id'],
                                    'remove': true,
                                  });
                                }
                              },
                      ),
                    ],
                  ),
                ),
                if (editing == d['id'])
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: dishForm(d),
                  ),
              ],
            ),
          ),
      ],
    ]);
  }

  int dishRevision = 0, invoiceRevision = 0;
  String commission() =>
      ((data!['commissionBps'] ?? 0) / 100).toStringAsFixed(2);
  Widget orders() {
    const stages = {
      'new': 'قيد التحضير',
      'ready': 'جاهز للاستلام',
      'picked': 'بالطريق',
      'done': 'تم التسليم',
    };
    final all = list(data!['orders']);
    return page([
      if (role == 'driver')
        Card(
          child: SwitchListTile(
            secondary: const LineIcon('bike'),
            title: const Text('متاح للتوصيل'),
            subtitle: Text(
              locationError ??
                  'يشارك التطبيق موقعك عندما تكون متاحًا وأثناء الطلب النشط',
            ),
            value: courierOnline,
            onChanged: (v) async {
              if (v) {
                await updateCourierLocation(enabling: true);
              } else {
                await action(context, () async {
                  await widget.api.call('PATCH', 'profile/driver', {
                    'online': false,
                  });
                });
              }
            },
          ),
        ),
      if (all.isEmpty) ...[
        const SizedBox(height: 12),
        const SizedBox(
          height: 190,
          child: BrandPhoto(
            asset: deliveryPhoto,
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'ما في طلبات بعد',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        if (role == 'customer') button('تصفّح المتاجر', () => switchTab(0)),
        if (role == 'driver' && !courierOnline)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'فعّل «متاح للتوصيل» حتى تصلك الطلبات الجديدة هنا.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
      for (final o in all)
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              heading('receipt', o['restaurant']),
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    label: Text(stages[o['state']] ?? 'طلب'),
                    backgroundColor: gold,
                    labelStyle: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w700,
                    ),
                    side: BorderSide.none,
                  ),
                  if (o['at'] is int)
                    Text(when(DateTime.fromMillisecondsSinceEpoch(o['at']))),
                ],
              ),
              for (final line in list(o['lines']))
                metric(line['name'], '× ${line["qty"]}'),
              const Divider(height: 1),
              metric('المنتجات والخدمات', syp(o['subtotal'])),
              if (role == 'customer') ...[
                metric('التوصيل', syp(o['fee'])),
                metric('الإجمالي', syp(o['fee'] + o['subtotal'])),
              ],
              if (role == 'driver' || role == 'admin') ...[
                metric('أجرة المندوب', syp(o['driverPay'] ?? o['fee'])),
                metric('حصة الزبون', syp(o['fee'])),
              ],
              if (role != 'customer')
                metric('حصة المتجر من التوصيل', syp(o['restaurantFee'] ?? 0)),
              if (role == 'restaurant' || role == 'admin') ...[
                metric('عمولة وصّل', syp(o['commission'] ?? 0)),
                metric('صافي المتجر', syp(o['restaurantNet'] ?? o['subtotal'])),
              ],
              const Divider(height: 1),
              if (o['type'] == 'pickup')
                const Text('استلام من المتجر')
              else if (role != 'driver')
                metric('المندوب', o['driverName'] ?? ''),
              if (role == 'customer' &&
                  o['state'] == 'picked' &&
                  o['destination'] != null)
                button(
                  'تتبّع المندوب على الخريطة',
                  () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TrackingPage(widget.api, o),
                    ),
                  ),
                ),
              Row(
                spacing: 10,
                children: [
                  const LineIcon('pin'),
                  Expanded(child: Text(o['address'] ?? '')),
                ],
              ),
              SelectableText(o['phone'] ?? ''),
              if (role == 'driver')
                TextButton(
                  onPressed: () => openLink(
                    context,
                    Uri.https('www.openstreetmap.org', '/', {
                      'mlat':
                          '${(o['state'] == 'picked' ? ((o['destination'] as Json?)?['lat']) : null) ?? o['lat']}',
                      'mlon':
                          '${(o['state'] == 'picked' ? ((o['destination'] as Json?)?['lng']) : null) ?? o['lng']}',
                    }),
                  ),
                  child: Text(
                    o['state'] == 'picked' ? 'موقع التسليم' : 'موقع المتجر',
                  ),
                ),
              if ((role == 'restaurant' &&
                      (o['state'] == 'new' ||
                          (o['state'] == 'ready' && o['type'] == 'pickup'))) ||
                  (role == 'driver' &&
                      ['ready', 'picked'].contains(o['state'])))
                button(
                  o['state'] == 'new'
                      ? 'جاهز للاستلام'
                      : o['state'] == 'ready' && o['type'] != 'pickup'
                      ? 'استلمت الطلب'
                      : 'تم التسليم',
                  () => send('advance', {'id': o['id'], 'state': o['state']}),
                ),
            ],
          ),
        ),
    ]);
  }

  static const payoutSchedule =
      'تحوّل الإدارة مستحقات المتاجر يدويًا عبر شام كاش يوميًا من ١٠ مساءً حتى منتصف الليل بتوقيت سوريا.';

  Widget codeCard(Json code) => Column(
    children: [
      if (code['image'] case final String image)
        Image.memory(
          base64Decode(image),
          width: 220,
          height: 220,
          fit: BoxFit.contain,
          semanticLabel: 'باركود شام كاش',
        ),
      SelectableText(code['address'] as String),
      TextButton.icon(
        icon: const Icon(Icons.copy),
        label: const Text('نسخ رقم الحساب'),
        onPressed: () =>
            Clipboard.setData(ClipboardData(text: code['address'])),
      ),
    ],
  );

  Json? code;
  String? codeSource;
  Future<void> loadCode(String endpoint) async {
    if (codeSource == endpoint) {
      setState(() {
        code = null;
        codeSource = null;
      });
      return;
    }
    await action(context, () async {
      final result = await widget.api.call('GET', endpoint);
      if (mounted) {
        setState(() {
          code = result;
          codeSource = endpoint;
        });
      }
    });
  }

  Widget codeEditor(String path, {String address = ''}) => InlineForm(
    fields: [
      Field(
        'address',
        'رقم حساب شام كاش أو عنوانه',
        'wallet',
        initial: address,
        kind: InputKind.wallet,
        limit: 128,
      ),
    ],
    busy: busy,
    label: 'اختيار صورة الباركود وحفظها',
    submit: (form) => action(context, () async {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final image = await file.readAsBytes();
      if (image.length > 330000) {
        throw const WasselException('اختر صورة JPG أو PNG أصغر للباركود');
      }
      if (!mounted ||
          !await confirm(
            context,
            'هل الباركود والرقم ${form["address"]} يعودان لنفس محفظة شام كاش؟',
          )) {
        return;
      }
      await send(
        path,
        {...form, 'image': base64Encode(image)},
        done: () {
          code = null;
          codeSource = null;
        },
      );
    }),
  );

  List<Widget> displayCode(String endpoint, String label) => [
    OutlinedButton.icon(
      onPressed: busy ? null : () => loadCode(endpoint),
      icon: const Icon(Icons.qr_code_rounded),
      label: Text(codeSource == endpoint ? 'إخفاء الباركود' : label),
    ),
    if (codeSource == endpoint)
      code!.isEmpty ? const Text('لم يُرفع باركود بعد') : codeCard(code!),
  ];

  List<Widget> payout(String uid) {
    final endpoint = 'market/payout-profile/$uid';
    final open = codeSource == endpoint;
    final destination = open ? code! : <String, dynamic>{};
    final exists = destination['address'] != null;
    final verified = destination['verified'] == true;
    final details = {'uid': uid, 'revision': destination['revision']};
    return [
      OutlinedButton.icon(
        icon: const LineIcon('wallet'),
        label: Text(
          open
              ? 'إخفاء التفاصيل'
              : role == 'admin'
              ? 'الهوية وتسوية المستحقات'
              : 'بيانات استلام المستحقات',
        ),
        onPressed: busy ? null : () => loadCode(endpoint),
      ),
      if (open) ...[
        metric('المستحقات', syp(destination['balance'])),
        Text(
          !exists
              ? 'لم يُرفع باركود بعد'
              : verified
              ? 'الهوية والباركود معتمدان'
              : 'بانتظار التحقق من الهوية والباركود',
        ),
        if (exists) codeCard(destination),
        if (role == 'restaurant' || role == 'driver')
          codeEditor('payout-profile', address: destination['address'] ?? ''),
        if (role == 'admin' && exists)
          OutlinedButton(
            onPressed: busy
                ? null
                : () async {
                    if (await confirm(
                      context,
                      verified ? 'إلغاء اعتماد بيانات هذا الحساب؟' : 'هل تحققت من هوية صاحب الحساب وطابقت اسمه ورقمه والباركود؟',
                    )) {
                      await send(
                        'payout-review',
                        {...details, 'verified': !verified},
                        done: () {
                          code = null;
                          codeSource = null;
                        },
                      );
                    }
                  },
            child: Text(verified ? 'إلغاء الاعتماد' : 'تأكيد الهوية والباركود'),
          ),
        if (role == 'admin' && verified)
          InlineForm(
            fields: const [
              Field(
                'amount',
                'المبلغ المحوّل بالليرة السورية',
                'wallet',
                kind: InputKind.amount,
              ),
              Field(
                'reference',
                'رقم الحوالة المنفّذة',
                'receipt',
                kind: InputKind.reference,
              ),
            ],
            label: 'تسجيل حوالة منفّذة',
            busy: busy,
            submit: (form) async {
              if (await confirm(
                context,
                'تسجيل حوالة ${syp(form["amount"])} وخصمها من مستحقات صاحب الحساب؟',
              )) {
                await send(
                  'record-payout',
                  {...details, ...form},
                  done: () {
                    code = null;
                    codeSource = null;
                  },
                );
              }
            },
          ),
      ],
    ];
  }

  Widget admin() {
    final people = list(data!['people']).toList()
      ..sort(
        (a, b) => (a['identityStatus'] == 'pending' ? 0 : 1).compareTo(
          b['identityStatus'] == 'pending' ? 0 : 1,
        ),
      );
    return page([
      hero(
        syp(data!['commissionBalance'] ?? 0),
        'إجمالي عمولات وصّل',
        icon: 'trend',
      ),
      panel('shop', 'أقسام الخدمات', [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final category in categories)
              Chip(label: Text(category['name'])),
          ],
        ),
        InlineForm(
          key: ValueKey(categories.length),
          fields: const [Field('name', 'اسم قسم الخدمة', 'shop', limit: 55)],
          busy: busy,
          label: 'إضافة قسم خدمة',
          submit: (form) => send('categories', form),
        ),
      ]),
      panel('bike', 'أجرة التوصيل لكل كيلومتر', [
        const Text('يدفع الزبون أجرة المندوب بحسب المسافة عبر الطرق.'),
        InlineForm(
          key: ValueKey(data!['ratePerKm']),
          fields: [
            Field(
              'ratePerKm',
              'ليرة سورية لكل كيلومتر',
              'wallet',
              kind: InputKind.fee,
              initial: '${data!["ratePerKm"] ?? ""}',
            ),
          ],
          busy: busy,
          label: 'حفظ أجرة المندوب',
          submit: (form) => send('fee', form),
        ),
      ]),
      panel('trend', 'عمولة وصّل', [
        InlineForm(
          key: ValueKey(commission()),
          fields: [
            Field(
              'basisPoints',
              'نسبة الربح من ثمن المنتجات والخدمات ٪',
              'trend',
              kind: InputKind.percent,
              initial: commission(),
            ),
          ],
          busy: busy,
          label: 'حفظ النسبة',
          submit: (form) => send('commission', form),
        ),
      ]),
      panel('wallet', 'حساب استقبال دفعات الزبائن', [
        ...displayCode('market/deposit-code', 'عرض الباركود الحالي'),
        codeEditor('deposit-code'),
      ]),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Text(payoutSchedule),
      ),
      heading('user', 'الحسابات • ${people.length}'),
      for (final p in people)
        panel(roleIcon[p['role']] ?? 'user', p['name'] ?? 'حساب', [
          Text(roles[p['role']] ?? ''),
          if (['restaurant', 'driver'].contains(p['role'])) ...payout(p['id']),
          if (p['identityStatus'] == 'pending') ...[
            Text(
              p['request'] == null
                  ? 'طلب توثيق هوية'
                  : 'طلب تفعيل ${roles[p["request"]]}',
            ),
            button('مراجعة الصور والبيانات', () => reviewIdentity(p['id'])),
          ],
        ], key: ValueKey(p['id'])),
    ]);
  }

  Future<void> reviewIdentity(String uid) => action(context, () async {
    final submission = await widget.api.call('GET', 'market/identity/$uid');
    if (!mounted) return;
    final photos = (submission['photos'] as Json).map(
      (key, value) => MapEntry(key, MemoryImage(base64Decode(value))),
    );
    final application = submission['application'] as Json?;
    final decision = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('مراجعة الهوية')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (application != null) Text(application['fullName']),
              if (application?['restaurantName'] != null) ...[
                Text(
                  '${application!["restaurantName"]} • @${application["username"]}',
                ),
                const Text('وافق صاحب المتجر على عمولة وصّل'),
              ],
              for (final entry in photos.entries) ...[
                Text(
                  identityLabels[entry.key] ??
                      workplaceLabel(submission['role']),
                ),
                InteractiveViewer(
                  child: Image(image: entry.value, fit: BoxFit.contain),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('اعتماد'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('رفض'),
              ),
            ],
          ),
        ),
      ),
    );
    for (final image in photos.values) {
      await image.evict();
    }
    if (decision != null &&
        mounted &&
        await confirm(
          context,
          decision ? 'تأكيد اعتماد الطلب؟' : 'تأكيد رفض الطلب؟',
        )) {
      await send('review', {
        'uid': uid,
        'revision': submission['revision'],
        'accept': decision,
      });
    }
  });

  String when(DateTime date) {
    final local = MaterialLocalizations.of(context);
    return '${local.formatShortDate(date)} • ${TimeOfDay.fromDateTime(date).format(context)}';
  }

  Widget wallet() => page([
    hero(
      syp(data!['balance']),
      'الرصيد المتاح • ${widget.user.value("name")}',
      icon: 'wallet',
    ),
    if (role == 'restaurant' || role == 'driver')
      panel(
        role == 'restaurant' ? 'shop' : 'bike',
        role == 'restaurant' ? 'مستحقات المتجر' : 'مستحقات التوصيل',
        [
          if (role == 'restaurant') const Text(payoutSchedule),
          ...payout(widget.user.id),
        ],
      ),
    if (role == 'customer') ...[
      panel('plus', 'شحن عبر شام كاش', [
        const Text(
          'اختر قيمة أو اكتبها، ثم حوّل المبلغ نفسه إلى عنوان الفاتورة خلال ٣٠ دقيقة.',
        ),
        InlineForm(
          key: ValueKey(invoiceRevision),
          amounts: true,
          fields: const [
            Field(
              'amount',
              'المبلغ بالليرة السورية',
              'wallet',
              kind: InputKind.amount,
            ),
          ],
          busy: busy,
          label: 'إنشاء فاتورة',
          submit: (form) =>
              send('invoice', form, done: () => invoiceRevision++),
        ),
      ]),
      for (final b in list(data!['pending']))
        panel('receipt', 'فاتورة ${syp(b["amount"])}', [
          Text('رقم الفاتورة ${b["id"]}'),
          Text(
            'انتهاء الصلاحية • ${when(DateTime.parse(b["expiresAt"]).toLocal())}',
          ),
          SelectableText(b['identifier']),
          if (b['depositCode'] != null)
            ...displayCode(
              'market/invoice-code/${b["id"]}',
              'عرض باركود الدفع',
            ),
          OutlinedButton.icon(
            icon: const LineIcon('copy'),
            label: const Text('نسخ عنوان شام كاش'),
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: b['identifier'])),
          ),
          InlineForm(
            fields: const [Field('reference', 'رقم حوالة شام كاش', 'note')],
            busy: busy,
            label: 'تحقّق من الدفع',
            submit: (form) => send('verify', {'id': b['id'], ...form}),
          ),
        ], key: ValueKey(b['id'])),
    ],
    const SizedBox(height: 12),
    heading('clock', 'آخر الحركات'),
    if (list(data!['history']).isEmpty)
      const Empty('لا توجد حركات حتى الآن', icon: Icons.receipt_long_outlined),
    for (final h in list(data!['history']))
      Card(
        child: ListTile(
          leading: Icon(h['delta'] < 0 ? Icons.north_east : Icons.south_west),
          title: Text(
            syp(h['delta']),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            '${(h["id"] as String).startsWith("deposit-")
                ? "إيداع شام كاش"
                : h["id"].startsWith("payout-")
                ? "تحويل يدوي • ${h["reference"]}"
                : "طلب"} • ${when(DateTime.fromMillisecondsSinceEpoch(h["at"]))}',
          ),
        ),
      ),
  ]);
}
