import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import '../core/brand.dart';
import '../core/ui.dart';
import '../core/wassel_data.dart';
import 'account.dart';
import 'location.dart';
import 'notifications.dart';

const roles = {
  'customer': 'زبون',
  'restaurant': 'مطعم',
  'driver': 'مندوب توصيل',
  'admin': 'الإدارة',
};
const paths = {
  'customer': 'M5 8H19L21 21H3L5 8ZM8 10V6A4 4 0 0 1 16 6V10',
  'restaurant': 'M4 11V21H20V11M3 4H21L23 10Q20 14 17 10Q14 14 12 10Q9 14 6 10Q3 14 1 10ZM9 21V15H15V21',
  'driver': 'M2 6H14V17H8M14 9H19L22 13V17H20M14 17H16M1 10H9M2 13H6M8 18A2 2 0 1 0 4 18A2 2 0 1 0 8 18M20 18A2 2 0 1 0 16 18A2 2 0 1 0 20 18',
  'wallet': 'M21 9V6H5A2 2 0 0 1 5 2H18V6M3 4V19Q3 21 5 21H21V16M22 10H16A3 3 0 0 0 16 16H22ZM16 13H17',
  'map': 'M19 9Q19 14 12 22Q5 14 5 9A7 7 0 0 1 19 9ZM15 9A3 3 0 1 1 9 9A3 3 0 1 1 15 9',
  'orders': 'M5 2H19V22L15 19L12 22L9 19L5 22ZM9 8H15M9 12H14',
  'profile': 'M16 7A4 4 0 1 1 8 7A4 4 0 1 1 16 7M4 21A8 7 0 0 1 20 21',
  'bell': 'M3 18H21L19 15V10A7 7 0 0 0 5 10V15ZM10 21Q12 23 14 21M12 1V3',
};
Widget glyph(String key, [Color color = brandRose]) => SvgPicture.string(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="${paths[key]}" fill="none" stroke="black" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  width: 26,
  height: 26,
  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
);
List<Json> list(dynamic value) => (value as List? ?? []).cast<Json>();
LatLng coords(Json r) =>
    LatLng((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble());

class Market extends StatefulWidget {
  const Market(this.api, this.user, {required this.legacy, super.key});
  final WasselData api;
  final Entry user;
  final Widget Function() legacy;
  @override
  State<Market> createState() => _MarketState();
}

class _MarketState extends State<Market> {
  String get role => widget.user.value('role');
  late bool entered = role == 'admin';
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
  Timer? timer;
  String? selected;
  Map<String, int> cart = {};
  String key = const Uuid().v4();
  List<(String, String)> get tabs => [
    if (role == 'customer') ...[('restaurant', 'الرئيسية'), ('map', 'قريبة')],
    if (role == 'restaurant') ('restaurant', 'مطعمي'),
    if (role == 'admin') ('profile', 'الحسابات'),
    ('orders', 'الطلبات'),
    ('wallet', 'المحفظة'),
    ('profile', 'حسابي'),
  ];
  @override
  void initState() {
    super.initState();
    inbox.start();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (entered && !busy && tab != tabs.length - 1) refresh();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    inbox.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final ticket = ++sequence;
    try {
      final result = await widget.api.call('GET', 'market');
      if (mounted && ticket == sequence)
        setState(() {
          data = result;
          error = null;
        });
    } catch (e) {
      if (mounted && ticket == sequence)
        setState(() => error = describeError(e));
    }
  }

  Future<void> send(String path, Json body, {VoidCallback? done}) async {
    if (busy) return;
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
              entered = true;
              tab = tabs.length - 3;
              selected = null;
            });
            refresh();
          },
        ),
      ),
    );
  }

  Future<String?> ask(
    String title, {
    String initial = '',
    bool numeric = false,
  }) async {
    String value = initial;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          keyboardType: numeric ? TextInputType.number : TextInputType.text,
          onChanged: (s) => value = s,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: const Text('متابعة'),
          ),
        ],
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
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) glyph(icon, gold),
        const SizedBox(height: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 26,
            color: brandCream,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(note, style: const TextStyle(color: gold, fontSize: 16)),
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
      padding: const EdgeInsets.all(16),
      children: children,
    ),
  );
  Widget gate() => page([
    hero('كيف بدك تستخدم Wassel؟', 'اختار نوع حسابك لنجهّز صفحتك'),
    for (final k in ['customer', 'restaurant', 'driver'])
      Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: ListTile(
          contentPadding: const EdgeInsets.all(16),
          leading: CircleAvatar(backgroundColor: brandCream, child: glyph(k)),
          title: Text(
            roles[k]!,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
          ),
          subtitle: Text(
            k == 'customer'
                ? 'اكتشف المطاعم واطلب وجبتك'
                : k == 'restaurant'
                ? 'اعرض أطباقك وتابع مبيعاتك'
                : 'استلم الطلبات وتابع أرباحك',
          ),
          trailing: const Icon(Icons.chevron_left),
          onTap: busy
              ? null
              : () async {
                  if (k == role) {
                    setState(() => entered = true);
                    return;
                  }
                  if (role != 'customer') {
                    message(context, 'هذا الحساب مسجل بصفة ${roles[role]}');
                    return;
                  }
                  if (await confirm(
                    context,
                    'إرسال طلب تفعيل حساب ${roles[k]} للإدارة؟',
                  ))
                    await send('request', {'role': k});
                },
        ),
      ),
    if (widget.user.value('request').isNotEmpty)
      Text(
        'طلب تفعيل حساب ${roles[widget.user.value("request")]} قيد المراجعة',
      ),
    TextButton(
      onPressed: widget.api.signOut,
      child: const Text('تسجيل الخروج'),
    ),
  ]);
  @override
  Widget build(BuildContext context) {
    final section = tabs[tab].$2;
    return Scaffold(
      appBar: AppBar(
        title: Text(!entered || tab == 0 ? 'Wassel' : section),
        actions: [
          if (entered)
            ListenableBuilder(
              listenable: inbox,
              builder: (_, child) => IconButton(
                tooltip: 'الإشعارات',
                onPressed: showInbox,
                icon: Badge(
                  isLabelVisible: inbox.unread > 0,
                  child: glyph('bell'),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: !entered
          ? null
          : NavigationBar(
              selectedIndex: tab,
              height: 74,
              onDestinationSelected: (i) {
                setState(() {
                  tab = i;
                  selected = null;
                });
                refresh();
                if (tabs[i].$1 == 'map' && here == null) locate();
              },
              destinations: [
                for (final t in tabs)
                  NavigationDestination(icon: glyph(t.$1), label: t.$2),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              TextButton(
                onPressed: refresh,
                child: Text('$error • إعادة المحاولة'),
              ),
            Expanded(
              child: !entered
                  ? gate()
                  : section == 'حسابي'
                  ? Column(
                      children: [
                        if (role != 'restaurant')
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => widget.legacy(),
                              ),
                            ),
                            child: const Text('السجل والخدمات السابقة'),
                          ),
                        Expanded(child: AccountPage(widget.api, widget.user)),
                      ],
                    )
                  : data == null
                  ? const Center(child: CircularProgressIndicator())
                  : switch (section) {
                      'الحسابات' => admin(),
                      'الطلبات' => orders(),
                      'المحفظة' => wallet(),
                      'مطعمي' => merchant(),
                      _ => discover(section == 'قريبة'),
                    },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> locate() => action(context, () async {
    if (await Geolocator.checkPermission() == LocationPermission.denied)
      await Geolocator.requestPermission();
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        timeLimit: Duration(seconds: 15),
      ),
    );
    if (mounted) setState(() => here = LatLng(p.latitude, p.longitude));
  });
  void choose(Json r) {
    if (r['open'] != true) {
      message(context, 'المطعم مغلق حاليًا');
      return;
    }
    setState(() {
      selected = r['id'];
      cart.clear();
      key = const Uuid().v4();
    });
  }

  Widget discover(bool nearby) {
    final shops = list(data!['shops']).toList();
    final r = shops.where((e) => e['id'] == selected).firstOrNull;
    if (r != null) return menu(r);
    double km(Json r) =>
        Geolocator.distanceBetween(
          here!.latitude,
          here!.longitude,
          coords(r).latitude,
          coords(r).longitude,
        ) /
        1000;
    if (nearby && here != null) shops.sort((a, b) => km(a).compareTo(km(b)));
    return page([
      if (!nearby)
        const SizedBox(
          height: 155,
          child: BrandPhoto(
            asset: menuPhoto,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'شو مشتهي اليوم؟',
                style: TextStyle(
                  color: brandCream,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      if (nearby) ...[
        button('تحديد موقعي', locate),
        if (here != null)
          SizedBox(
            height: 320,
            child: FlutterMap(
              key: ValueKey(here),
              options: MapOptions(initialCenter: here!, initialZoom: 13),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'app.supportcaro.wassel',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: here!,
                      child: const Icon(Icons.my_location, color: Colors.blue),
                    ),
                    for (final s in shops)
                      Marker(
                        point: coords(s),
                        width: 48,
                        height: 48,
                        child: IconButton.filled(
                          tooltip: s['name'],
                          onPressed: () => choose(s),
                          icon: const Icon(Icons.restaurant),
                        ),
                      ),
                  ],
                ),
                SimpleAttributionLayer.singleLink(
                  text: '© OpenStreetMap',
                  onTap: () => openLink(
                    context,
                    Uri.https('www.openstreetmap.org', '/copyright'),
                  ),
                ),
              ],
            ),
          ),
      ],
      const SizedBox(height: 14),
      if (shops.isEmpty) const Empty('لا توجد مطاعم بعد'),
      for (final s in shops)
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: glyph('restaurant'),
            title: Text(s['name']),
            subtitle: Text(
              '${s["description"]}\n${s["open"] ? "مفتوح" : "مغلق"} ${nearby && here != null ? "• ${km(s).toStringAsFixed(1)} كم" : ""}',
            ),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => choose(s),
          ),
        ),
    ]);
  }

  Widget menu(Json r) {
    final dishes = list(r['menu']);
    final total = dishes.fold<int>(
      0,
      (s, d) => s + (d['price'] as int) * (cart[d['id']] ?? 0),
    );
    final fee = data!['fee'] as int;
    final restaurantFee = (data!['restaurantFee'] as int?) ?? 0;
    return page([
      TextButton(
        onPressed: () => setState(() => selected = null),
        child: const Text('كل المطاعم'),
      ),
      hero(r['name'], r['description']),
      if (dishes.isEmpty) const Empty('لا توجد أطباق حاليًا'),
      for (final d in dishes)
        Card(
          child: ListTile(
            title: Text(d['name']),
            subtitle: Text('${d["price"]} ل.س'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final step in [-1, 0, 1])
                  if (step == 0)
                    Text('${cart[d["id"]] ?? 0}')
                  else
                    IconButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              cart[d['id']] = ((cart[d['id']] ?? 0) + step)
                                  .clamp(0, 99)
                                  .toInt();
                              key = const Uuid().v4();
                            }),
                      icon: Icon(
                        step == 1
                            ? Icons.add_circle
                            : Icons.remove_circle_outline,
                      ),
                    ),
              ],
            ),
          ),
        ),
      if (total > 0) ...[
        hero(
          '${total + fee} ل.س',
          'الوجبات $total • التوصيل $fee • رصيدك ${data!["balance"]}',
        ),
        if (fee + restaurantFee == 0)
          const Text('بانتظار تحديد أجرة التوصيل')
        else
          button('الدفع من المحفظة', () async {
            if (widget.user.value('phone').isEmpty) {
              message(context, 'أضف رقم هاتفك من حسابي أولاً');
              return;
            }
            final address = await ask('عنوان التوصيل بالتفصيل');
            if (address == null ||
                address.isEmpty ||
                !mounted ||
                !await confirm(context, 'تأكيد خصم ${total + fee} ل.س؟'))
              return;
            await send(
              'buy',
              {
                'key': key,
                'address': address,
                'shop': r['id'],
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
                selected = null;
                tab = 2;
              },
            );
          }),
      ],
    ]);
  }

  Widget merchant() {
    final shop = list(data!['shops']).firstOrNull;
    Future<void> edit([Json? dish]) async {
      final name = await ask('اسم الطبق', initial: dish?['name'] ?? '');
      if (name == null || name.isEmpty || !mounted) return;
      final price = await ask(
        'السعر بالليرة السورية',
        numeric: true,
        initial: dish?['price']?.toString() ?? '',
      );
      if (price != null)
        await send('dish', {
          'id': dish?['id'],
          'name': name,
          'price': int.tryParse(price),
        });
    }

    return page([
      Text(
        'مساهمتك في أجرة المندوب ${data!["restaurantFee"] ?? 0} ل.س لكل طلب • عمولة Wassel ${((data!["commissionBps"] ?? 0) / 100).toStringAsFixed(2)}٪',
      ),
      hero(
        shop?['name'] ?? 'افتح مطعمك',
        shop?['description'] ?? 'أضف الاسم والموقع ثم جهّز قائمة الطعام',
        icon: 'restaurant',
      ),
      button('اسم المطعم ووصفه وموقعه', () async {
        final name = await ask('اسم المطعم', initial: shop?['name'] ?? '');
        if (name == null || !mounted) return;
        final description = await ask(
          'وصف المطبخ',
          initial: shop?['description'] ?? '',
        );
        if (description == null || !mounted) return;
        final point = await Navigator.push<DeliveryPoint>(
          context,
          MaterialPageRoute(
            builder: (_) => LocationPage(
              initial: shop == null ? null : DeliveryPoint(coords(shop)),
            ),
          ),
        );
        if (point != null)
          await send('shop', {
            'name': name,
            'description': description,
            ...point.fields,
            'open': shop?['open'] ?? false,
          });
      }),
      if (shop != null) ...[
        SwitchListTile(
          title: const Text('استقبال الطلبات'),
          value: shop['open'],
          onChanged: (v) => send('shop', {...shop, 'open': v}),
        ),
        button('إضافة طبق', () => edit()),
        for (final d in list(shop['menu']))
          Card(
            child: ListTile(
              title: Text(d['name']),
              subtitle: Text('${d["price"]} ل.س'),
              onTap: () => edit(d),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirm(context, 'حذف الطبق؟'))
                    await send('dish', {'id': d['id'], 'remove': true});
                },
              ),
            ),
          ),
      ],
    ]);
  }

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
        SwitchListTile(
          title: const Text('متاح للتوصيل'),
          value: widget.user.enabled('online'),
          onChanged: (v) => action(context, () async {
            await widget.api.call('PATCH', 'profile/driver', {'online': v});
          }),
        ),
      if (all.isEmpty) const Empty('ما في طلبات بعد'),
      for (final o in all)
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${o["restaurant"]}  •  ${stages[o["state"]]}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                list(o['lines'])
                    .map((d) => '${d["qty"]} × ${d["name"]}')
                    .join('، '),
              ),
              Text('الطعام ${o["subtotal"]} ل.س'),
              if (role == 'customer') Text('أجرتك للتوصيل ${o["fee"]} ل.س'),
              if (role == 'driver' || role == 'admin')
                Text(
                  'أجرة المندوب ${o["driverPay"] ?? o["fee"]} ل.س • من الزبون ${o["fee"]} • من المطعم ${o["restaurantFee"] ?? 0}',
                ),
              if (role == 'restaurant' || role == 'admin')
                Text(
                  'مساهمة المطعم ${o["restaurantFee"] ?? 0} • عمولة Wassel ${o["commission"] ?? 0} • صافي المطعم ${o["restaurantNet"] ?? o["subtotal"]} ل.س',
                ),
              Text(
                'المندوب ${o["driverName"]}\n${o["address"]} • ${o["phone"]}',
              ),
              if (role == 'driver')
                TextButton(
                  onPressed: () => openLink(
                    context,
                    Uri.https('www.google.com', '/maps/search/', {
                      'api': '1',
                      'query': '${o["lat"]},${o["lng"]}',
                    }),
                  ),
                  child: const Text('موقع المطعم'),
                ),
              if ((role == 'restaurant' && o['state'] == 'new') ||
                  (role == 'driver' &&
                      ['ready', 'picked'].contains(o['state'])))
                button(
                  o['state'] == 'new'
                      ? 'جاهز للاستلام'
                      : o['state'] == 'ready'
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
      'تحوّل الإدارة مستحقات المطاعم يدويًا عبر شام كاش يوميًا من ١٠ مساءً حتى منتصف الليل بتوقيت سوريا.';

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

  Future<void> editCode(String path, {String address = ''}) async {
    final entered = await ask('رقم حساب شام كاش أو عنوانه', initial: address);
    if (entered == null || entered.isEmpty || !mounted) return;
    await action(context, () async {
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
            'هل الباركود ورقم الحساب يعودان لنفس محفظة شام كاش؟',
          ))
        return;
      await send(path, {'address': entered, 'image': base64Encode(image)});
    });
  }

  Future<void> showCode(String endpoint, String title) =>
      action(context, () async {
        final code = await widget.api.call('GET', endpoint);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: code.isEmpty
                  ? const Text('استخدم عنوان الدفع المبيّن على الفاتورة')
                  : codeCard(code),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        );
      });

  Future<void> payoutDetails(String uid, String name) =>
      action(context, () async {
        final destination = await widget.api.call(
          'GET',
          'market/payout-profile/$uid',
        );
        if (!mounted) return;
        final isAdmin = role == 'admin';
        final exists = destination['address'] != null;
        final verified = destination['verified'] == true;
        final operation = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(name),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(payoutSchedule),
                  Text('الرصيد ${destination["balance"]} ل.س'),
                  Text(
                    !exists
                        ? 'لم يُرفع باركود بعد'
                        : verified
                        ? 'الهوية والباركود معتمدان'
                        : 'بانتظار التحقق من الهوية والباركود',
                  ),
                  if (exists) codeCard(destination),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
              if (!isAdmin)
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, 'edit'),
                  child: const Text('رفع أو تغيير الباركود'),
                ),
              if (isAdmin && exists)
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, 'review'),
                  child: Text(
                    verified ? 'إلغاء الاعتماد' : 'تأكيد الهوية والباركود',
                  ),
                ),
              if (isAdmin && verified)
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, 'record'),
                  child: const Text('تسجيل حوالة منفّذة'),
                ),
            ],
          ),
        );
        if (operation == null || !mounted) return;
        final details = {'uid': uid, 'revision': destination['revision']};
        switch (operation) {
          case 'edit':
            await editCode(
              'payout-profile',
              address: destination['address'] ?? '',
            );
          case 'review':
            if (await confirm(
              context,
              verified
                  ? 'إلغاء اعتماد بيانات هذا المطعم؟'
                  : 'هل تحققت من هوية صاحب المطعم وطابقت اسمه ورقمه والباركود؟',
            )) {
              await send('payout-review', {...details, 'verified': !verified});
            }
          case 'record':
            final sum = await ask(
              'المبلغ المحوّل فعليًا من شام كاش',
              numeric: true,
            );
            if (sum == null || !mounted) return;
            final reference = await ask('رقم الحوالة المنفّذة في شام كاش');
            if (reference == null ||
                !mounted ||
                !await confirm(
                  context,
                  'تسجيل حوالة $sum ل.س وخصمها من مستحقات المطعم؟',
                ))
              return;
            await send('record-payout', {
              ...details,
              'amount': int.tryParse(sum),
              'reference': reference,
            });
        }
      });

  Widget admin() => page([
    hero(
      'إدارة Wassel',
      'عمولات المنصة ${data!["commissionBalance"] ?? 0} ل.س',
    ),
    Text(
      'أجرة التوصيل • الزبون ${data!["fee"]} ل.س • المطعم ${data!["restaurantFee"] ?? 0} ل.س',
    ),
    Text(
      'نسبة ربح Wassel ${((data!["commissionBps"] ?? 0) / 100).toStringAsFixed(2)}٪ من ثمن الوجبات',
    ),
    button('تحديد نسبة الربح', () async {
      final input = await ask('نسبة الربح من ٠ إلى ١٠٠٪', initial: '');
      if (input == null) return;
      final normalized = input.replaceAll('٫', '.').replaceAll(',', '.');
      final valid = RegExp(r'^\d{1,3}(\.\d{1,2})?$').hasMatch(normalized);
      if (!valid) {
        if (mounted)
          message(
            context,
            'أدخل النسبة بالأرقام مع منزلتين عشريتين على الأكثر',
          );
        return;
      }
      await send('commission', {
        'basisPoints': (double.parse(normalized) * 100).round(),
      });
    }),
    button(
      'عرض باركود الشحن الحالي',
      () => showCode('market/deposit-code', 'باركود الإدارة'),
    ),
    button('ضبط رقم وباركود الشحن', () => editCode('deposit-code')),
    const Padding(padding: EdgeInsets.all(12), child: Text(payoutSchedule)),
    button('تحديد أجرة المندوب لكل طلب', () async {
      final customer = await ask(
        'حصة الزبون من أجرة المندوب',
        numeric: true,
        initial: '${data!["fee"]}',
      );
      if (customer == null || !mounted) return;
      final restaurant = await ask(
        'حصة المطعم من أجرة المندوب',
        numeric: true,
        initial: '${data!["restaurantFee"] ?? 0}',
      );
      if (restaurant == null) return;
      await send('fee', {
        'fee': int.tryParse(customer),
        'restaurantFee': int.tryParse(restaurant),
      });
    }),
    for (final p in list(data!['people']))
      Panel(
        child: Column(
          children: [
            ListTile(
              title: Text(p['name'] ?? ''),
              subtitle: Text(roles[p['role']] ?? ''),
            ),
            if (p['role'] == 'restaurant')
              button(
                'اعتماد الهوية وتسوية المستحقات',
                () => payoutDetails(p['id'], p['name'] ?? 'المطعم'),
              ),
            if (p['request'] != null) ...[
              Text('طلب تفعيل ${roles[p["request"]]}'),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (final yes in [true, false])
                    button(
                      yes ? 'موافقة' : 'رفض',
                      () => send('review', {'uid': p['id'], 'accept': yes}),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
  ]);
  Widget wallet() => page([
    hero(
      '${data!["balance"]} ل.س',
      'الرصيد المتاح • ${widget.user.value("name")}',
      icon: 'wallet',
    ),
    if (role == 'restaurant')
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(payoutSchedule),
            const Text(
              'ثبّت باركود شام كاش ورقم حسابك مع الإدارة لإتمام التحقق من هويتك.',
            ),
            button(
              'بيانات استلام المستحقات',
              () => payoutDetails(widget.user.id, 'استلام مستحقات المطعم'),
            ),
          ],
        ),
      ),
    Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'شحن عبر شام كاش',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 21),
          ),
          const Text(
            'حدّد القيمة ثم حوّل المبلغ نفسه إلى عنوان الفاتورة خلال ٣٠ دقيقة.',
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final n in [5000, 10000, 25000])
                ActionChip(
                  label: Text('$n'),
                  onPressed: () async {
                    if (await confirm(context, 'إنشاء فاتورة بقيمة $n ل.س؟'))
                      await send('invoice', {'amount': n});
                  },
                ),
            ],
          ),
          button('مبلغ آخر', () async {
            final s = await ask('المبلغ بالليرة السورية', numeric: true);
            if (s != null) await send('invoice', {'amount': int.tryParse(s)});
          }),
        ],
      ),
    ),
    for (final b in list(data!['pending']))
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('فاتورة ${b["amount"]} ل.س • ${b["id"]}'),
            Text('تنتهي ${DateTime.parse(b["expiresAt"]).toLocal()}'),
            SelectableText(b['identifier']),
            if (b['depositCode'] != null)
              button(
                'عرض باركود الإدارة',
                () => showCode(
                  'market/invoice-code/${b["id"]}',
                  'باركود دفع الفاتورة',
                ),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('نسخ عنوان شام كاش'),
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: b['identifier'])),
            ),
            button('تحقّق من الدفع', () async {
              final s = await ask('رقم حوالة شام كاش');
              if (s != null)
                await send('verify', {'id': b['id'], 'reference': s});
            }),
          ],
        ),
      ),
    const SizedBox(height: 14),
    const Text(
      'آخر الحركات',
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
    ),
    for (final h in list(data!['history']))
      ListTile(
        leading: glyph('wallet'),
        title: Text('${h["delta"]} ل.س'),
        subtitle: Text(
          '${(h["id"] as String).startsWith("deposit-")
              ? "شحن شام كاش"
              : (h["id"] as String).startsWith("payout-")
              ? "تحويل يدوي • ${h["reference"]}"
              : "طلب"} • ${DateTime.fromMillisecondsSinceEpoch(h["at"])}',
        ),
      ),
  ]);
}
