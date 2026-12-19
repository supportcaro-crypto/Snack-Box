import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../core/config.dart';
import '../core/ui.dart';
import '../core/wassel_data.dart';
import 'account.dart';
import 'customer.dart';
import 'location.dart';

class ProductsPage extends StatelessWidget {
  const ProductsPage(this.api, this.products, {super.key});
  final WasselData api;
  final Stream<List<Entry>> products;

  void edit(BuildContext context, [Entry? item]) =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => _ProductEditor(api, item)));

  @override
  Widget build(BuildContext context) => Live(
    products,
    (items) => ListView(
      padding: const EdgeInsets.all(14),
      children: [
        FilledButton.icon(
          onPressed: () => edit(context),
          icon: const Icon(Icons.add),
          label: const Text('إضافة منتج'),
        ),
        for (final item in items)
          Card(
            child: ListTile(
              leading: SizedBox(
                width: 48,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ProductArt(item, height: 48),
                ),
              ),
              title: Text(item.value('name')),
              subtitle: Text(
                '${item.value('category', 'عام')} · ${item.enabled('available') ? 'متاح' : 'موقوف'}',
              ),
              trailing: Text(money(item.number('price'))),
              onTap: () => edit(context, item),
            ),
          ),
      ],
    ),
  );
}

class _ProductEditor extends StatefulWidget {
  const _ProductEditor(this.api, this.item);
  final WasselData api;
  final Entry? item;
  @override
  State<_ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends State<_ProductEditor> {
  late final name = TextEditingController(text: widget.item?.value('name'));
  late final desc = TextEditingController(text: widget.item?.value('desc'));
  late final category = TextEditingController(
    text: widget.item?.value('category'),
  );
  late final price = TextEditingController(text: widget.item?.value('price'));
  late final image = TextEditingController(text: widget.item?.value('img'));
  late bool available = widget.item?.enabled('available') ?? true;
  bool busy = false;

  @override
  void dispose() {
    for (final field in [name, desc, category, price, image]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    setState(() => busy = true);
    await action(context, work);
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.item == null ? 'إضافة منتج' : 'تعديل منتج'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (image.text.trim().isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ProductArt(
              Entry('', {'img': image.text.trim()}),
              height: 130,
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            if (WasselConfig.uploadsEnabled)
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        final url = await chooseImage(widget.api, 'product');
                        if (url != null && mounted) {
                          setState(() => image.text = url);
                        }
                      }),
                icon: const Icon(Icons.photo),
                label: const Text('اختيار صورة'),
              ),
            if (image.text.trim().isNotEmpty)
              TextButton(
                onPressed: busy ? null : () => setState(image.clear),
                child: const Text('حذف الصورة'),
              ),
          ],
        ),
        TextField(
          controller: image,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'رابط صورة HTTPS (اختياري)',
          ),
        ),
        const SizedBox(height: 12),
        for (final field in [
          (name, 'اسم المنتج'),
          (desc, 'الوصف'),
          (category, 'الفئة'),
          (price, 'السعر'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: field.$1,
              decoration: InputDecoration(labelText: field.$2),
              keyboardType: field.$1 == price
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
            ),
          ),
        SwitchListTile(
          title: const Text('المنتج متاح'),
          value: available,
          onChanged: busy ? null : (value) => setState(() => available = value),
        ),
        FilledButton(
          onPressed: busy
              ? null
              : () => run(() async {
                  final cost = double.tryParse(price.text.trim());
                  if (cost == null ||
                      !cost.isFinite ||
                      cost < 0 ||
                      name.text.trim().isEmpty) {
                    throw const WasselException(
                      'أدخل اسم المنتج وسعرًا صالحًا',
                    );
                  }
                  final imageUrl = image.text.trim();
                  final uri = Uri.tryParse(imageUrl);
                  if (imageUrl.isNotEmpty &&
                      (uri == null ||
                          uri.scheme != 'https' ||
                          uri.host.isEmpty)) {
                    throw const WasselException('أدخل رابط صورة يبدأ بـ HTTPS');
                  }
                  await widget.api.call(
                    'PUT',
                    'products/${Uri.encodeComponent(widget.item?.id ?? 'new')}',
                    {
                      'name': name.text,
                      'desc': desc.text,
                      'category': category.text,
                      'price': cost,
                      'img': imageUrl,
                      'available': available,
                    },
                  );
                  if (context.mounted) Navigator.pop(context);
                }),
          child: const Text('حفظ'),
        ),
        if (widget.item != null)
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    if (await confirm(context, 'حذف المنتج؟') &&
                        context.mounted) {
                      await run(() async {
                        await widget.api.call(
                          'DELETE',
                          'products/${Uri.encodeComponent(widget.item!.id)}',
                        );
                        if (context.mounted) Navigator.pop(context);
                      });
                    }
                  },
            child: const Text('حذف المنتج'),
          ),
      ],
    ),
  );
}

class DriversPage extends StatelessWidget {
  const DriversPage(this.api, this.drivers, this.orders, {super.key});
  final WasselData api;
  final Stream<List<Entry>> drivers;
  final Stream<List<Entry>> orders;
  @override
  Widget build(BuildContext context) => Live(
    drivers,
    (drivers) => Live(
      orders,
      (orders) => ListView(
        padding: const EdgeInsets.all(14),
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => _DriverEditor(api))),
            icon: const Icon(Icons.add),
            label: const Text('إضافة سائق'),
          ),
          for (final driver in drivers)
            _DriverCard(api, driver, orders, key: ValueKey(driver.id)),
        ],
      ),
    ),
  );
}

class _DriverCard extends StatelessWidget {
  const _DriverCard(this.api, this.driver, this.orders, {super.key});
  final WasselData api;
  final Entry driver;
  final List<Entry> orders;

  @override
  Widget build(BuildContext context) {
    final assigned = orders.where((o) => o.value('driverId') == driver.id);
    final cash = assigned
        .where((o) {
          final time = o.date('deliveredAt') ?? o.date('createdAt');
          return o.value('status') == 'delivered' &&
              o.value('pay') != 'paid' &&
              (time?.millisecondsSinceEpoch ?? 0) > driver.number('settledAt');
        })
        .fold<double>(0, (sum, o) => sum + o.number('total'));
    final active = assigned
        .where((o) => !['cancelled', 'delivered'].contains(o.value('status')))
        .length;
    final path = 'drivers/${Uri.encodeComponent(driver.id)}';
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delivery_dining),
            title: Text(driver.value('name')),
            subtitle: Text(driver.value('phone')),
            trailing: Text(driver.enabled('online') ? 'متاح' : 'غير متاح'),
          ),
          Text('طلبات نشطة $active · عهدة ${money(cash)}'),
          Wrap(
            spacing: 8,
            children: [
              if (cash > 0)
                TextButton(
                  onPressed: () async {
                    if (await confirm(context, 'تأكيد استلام العهدة؟') &&
                        context.mounted) {
                      await action(context, () async {
                        await api.call('PATCH', '$path/settle');
                      });
                    }
                  },
                  child: const Text('تسوية العهدة'),
                ),
              TextButton(
                onPressed: () async {
                  if (await confirm(context, 'حذف حساب السائق؟') &&
                      context.mounted) {
                    await action(context, () async {
                      await api.call('DELETE', path);
                    });
                  }
                },
                child: const Text('حذف السائق'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DriverEditor extends StatefulWidget {
  const _DriverEditor(this.api);
  final WasselData api;
  @override
  State<_DriverEditor> createState() => _DriverEditorState();
}

class _DriverEditorState extends State<_DriverEditor> {
  final fields = {
    'name': TextEditingController(),
    'username': TextEditingController(),
    'phone': TextEditingController(),
    'password': TextEditingController(),
  };
  bool busy = false;
  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('إضافة سائق')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final field in {
          'name': 'اسم السائق',
          'username': 'اسم المستخدم',
          'phone': 'رقم الهاتف',
          'password': 'كلمة المرور',
        }.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: fields[field.key],
              decoration: InputDecoration(labelText: field.value),
              obscureText: field.key == 'password',
            ),
          ),
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  setState(() => busy = true);
                  await action(context, () async {
                    await widget.api.call(
                      'POST',
                      'drivers',
                      fields.map(
                        (key, controller) => MapEntry(key, controller.text),
                      ),
                    );
                    if (context.mounted) Navigator.pop(context);
                  });
                  if (mounted) setState(() => busy = false);
                },
          child: const Text('إنشاء الحساب'),
        ),
      ],
    ),
  );
}

class StoreSettingsPage extends StatelessWidget {
  const StoreSettingsPage(this.api, this.hours, this.delivery, {super.key});
  final WasselData api;
  final Stream<Entry?> hours;
  final Stream<Entry?> delivery;
  @override
  Widget build(BuildContext context) => Live(
    hours,
    (hours) =>
        Live(delivery, (delivery) => _SettingsEditor(api, hours, delivery)),
  );
}

class _SettingsEditor extends StatefulWidget {
  const _SettingsEditor(this.api, this.hours, this.delivery);
  final WasselData api;
  final Entry? hours;
  final Entry? delivery;
  @override
  State<_SettingsEditor> createState() => _SettingsEditorState();
}

class _SettingsEditorState extends State<_SettingsEditor> {
  static const weekdays = [
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];
  late final days = List<Json>.generate(7, (i) {
    final saved = widget.hours?.data['days'];
    final item = saved is List && saved.length > i && saved[i] is Map
        ? Map<String, dynamic>.from(saved[i] as Map)
        : null;
    return {'open': true, 'from': '09:00', 'to': '23:00', ...?item};
  });
  late bool pause = widget.hours?.data['pause'] == true;
  late final rate = TextEditingController(text: widget.delivery?.value('rate'));
  late final address = TextEditingController(
    text: widget.delivery?.value('restAddr'),
  );
  late DeliveryPoint? point = widget.delivery?.data['restLat'] == null
      ? null
      : DeliveryPoint(
          LatLng(
            widget.delivery!.number('restLat'),
            widget.delivery!.number('restLng'),
          ),
        );
  bool busy = false;

  @override
  void dispose() {
    rate.dispose();
    address.dispose();
    super.dispose();
  }

  Future<void> save(String key, Json fields) async {
    setState(() => busy = true);
    await action(context, () async {
      await widget.api.call('PUT', 'settings/$key', fields);
    }, success: 'تم الحفظ');
    if (mounted) setState(() => busy = false);
  }

  Future<void> clock(Json day, String key) async {
    final old = (day[key] as String).split(':').map(int.parse).toList();
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: old.first, minute: old.last),
    );
    if (selected == null || !mounted) return;
    final hour = selected.hour.toString().padLeft(2, '0');
    final minute = selected.minute.toString().padLeft(2, '0');
    setState(() => day[key] = '$hour:$minute');
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('أوقات الدوام', style: Theme.of(context).textTheme.titleLarge),
            SwitchListTile(
              title: const Text('إيقاف الطلبات مؤقتًا'),
              value: pause,
              onChanged: (value) => setState(() => pause = value),
            ),
            for (final (index, day) in days.indexed)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Checkbox(
                    value: day['open'] == true,
                    onChanged: (value) => setState(() => day['open'] = value),
                  ),
                  Text(weekdays[index]),
                  TextButton(
                    onPressed: () => clock(day, 'from'),
                    child: Text(day['from'] as String),
                  ),
                  const Text('إلى'),
                  TextButton(
                    onPressed: () => clock(day, 'to'),
                    child: Text(day['to'] as String),
                  ),
                ],
              ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () => save('hours', {'days': days, 'pause': pause}),
              child: const Text('حفظ الدوام'),
            ),
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'إعدادات التوصيل',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final selected = await Navigator.of(context)
                    .push<DeliveryPoint>(
                      MaterialPageRoute(
                        builder: (_) => LocationPage(initial: point),
                      ),
                    );
                if (selected != null && mounted) {
                  setState(() => point = selected);
                }
              },
              icon: const Icon(Icons.location_on_outlined),
              label: Text(
                point == null ? 'حدد موقع المطعم' : 'تغيير موقع المطعم',
              ),
            ),
            TextField(
              controller: address,
              decoration: const InputDecoration(labelText: 'عنوان المطعم'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: rate,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'سعر الكيلومتر'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: busy
                  ? null
                  : () {
                      final pricing = double.tryParse(rate.text.trim());
                      if (point == null ||
                          pricing == null ||
                          !pricing.isFinite ||
                          pricing < 0 ||
                          address.text.trim().isEmpty) {
                        message(context, 'حدد الموقع والعنوان وسعر الكيلومتر');
                        return;
                      }
                      save('delivery', {
                        'restLat': point!.coordinates.latitude,
                        'restLng': point!.coordinates.longitude,
                        'restAddr': address.text,
                        'rate': pricing,
                      });
                    },
              child: const Text('حفظ التوصيل'),
            ),
          ],
        ),
      ),
    ],
  );
}
