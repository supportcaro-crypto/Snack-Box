import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/ui.dart';
import '../core/wassel_data.dart';
import 'location.dart';

const demoProducts = [
  Entry('burger', {
    'name': 'برغر الدار',
    'category': 'برغر',
    'price': 6.50,
    'desc': 'برغر مشوي مع صلصة الدار',
  }),
  Entry('pizza', {
    'name': 'بيتزا مارغريتا',
    'category': 'بيتزا',
    'price': 8.00,
    'desc': 'موزاريلا وطماطم وريحان',
  }),
  Entry('chicken', {
    'name': 'دجاج مقرمش',
    'category': 'وجبات',
    'price': 7.25,
    'desc': 'وجبة دجاج مع البطاطا',
  }),
  Entry('fries', {
    'name': 'بطاطا ذهبية',
    'category': 'جانبي',
    'price': 2.50,
    'desc': 'بطاطا مقرمشة بتتبيلة الدار',
  }),
  Entry('coffee', {
    'name': 'قهوة مثلجة',
    'category': 'مشروبات',
    'price': 3.50,
    'desc': 'قهوة باردة على الثلج',
  }),
  Entry('juice', {
    'name': 'عصير برتقال',
    'category': 'مشروبات',
    'price': 3.00,
    'desc': 'عصير برتقال منعش',
  }),
];

class CustomerMenu extends StatefulWidget {
  const CustomerMenu(
    this.products,
    this.quantities,
    this.change, {
    this.demo = false,
    super.key,
  });
  final List<Entry> products;
  final Map<String, int> quantities;
  final void Function(String, int) change;
  final bool demo;

  @override
  State<CustomerMenu> createState() => _CustomerMenuState();
}

class _CustomerMenuState extends State<CustomerMenu> {
  String category = '';
  String search = '';

  @override
  Widget build(BuildContext context) {
    final categories = widget.products
        .map((item) => item.value('category', 'عام'))
        .toSet();
    final selected = widget.products
        .where(
          (item) =>
              (category.isEmpty || item.value('category', 'عام') == category) &&
              '${item.value('name')} ${item.value('desc')}'
                  .toLowerCase()
                  .contains(search),
        )
        .toList();
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(
                      colors: [Color(0xff352034), Color(0xff751f47)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 10,
                        top: 8,
                        bottom: 8,
                        child: Opacity(
                          opacity: .86,
                          child: Image.asset(
                            'assets/wassel-icon.png',
                            width: 110,
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(126, 28, 22, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'وصّل',
                              style: TextStyle(
                                color: gold,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'شو عبالك\nتطلب اليوم؟',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 27,
                                height: 1.24,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (value) =>
                      setState(() => search = value.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    hintText: 'ابحث عن وجبة',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      label: const Text('الكل'),
                      selected: category.isEmpty,
                      onSelected: (_) => setState(() => category = ''),
                    ),
                    for (final name in categories)
                      ChoiceChip(
                        label: Text(name),
                        selected: category == name,
                        onSelected: (_) => setState(() => category = name),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (selected.isEmpty)
          const SliverToBoxAdapter(
            child: Empty('ما في وجبات مطابقة للبحث', icon: Icons.search_off),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 245,
                mainAxisExtent: 236,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: selected.length,
              itemBuilder: (context, index) {
                final item = selected[index];
                final count = widget.quantities[item.id] ?? 0;
                return Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ProductArt(item, demo: widget.demo, height: 107),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.value('name'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.value('desc'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                money(item.number('price')),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (!item.enabled('available'))
                              const Text('نفد')
                            else if (count > 0)
                              TextButton(
                                onPressed: () => widget.change(item.id, -1),
                                child: Text('− $count'),
                              ),
                            if (item.enabled('available'))
                              IconButton.filledTonal(
                                tooltip: 'أضف للسلة',
                                onPressed: () => widget.change(item.id, 1),
                                icon: const Icon(Icons.add, size: 20),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class ProductArt extends StatelessWidget {
  const ProductArt(
    this.item, {
    required this.height,
    this.demo = false,
    super.key,
  });
  final Entry item;
  final double height;
  final bool demo;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: Theme.of(context).colorScheme.secondaryContainer,
      height: height,
      child: const Icon(Icons.restaurant_menu, size: 38),
    );
    if (demo) {
      return Image.asset(
        'legacy/demo/${item.id}.jpg',
        height: height,
        fit: BoxFit.cover,
      );
    }
    final image = item.value('img');
    if (image.isEmpty) return fallback;
    return Image.network(
      image,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class CartController extends ChangeNotifier {
  CartController(this.uid);
  final String uid;
  final quantities = <String, int>{};
  final prefs = SharedPreferencesAsync();
  bool changed = false;
  bool disposed = false;
  String get key => 'wassel_cart_$uid';

  Future<void> restore() async {
    final raw = await prefs.getString(key);
    if (disposed || changed || raw == null) return;
    try {
      quantities.addAll(Map<String, int>.from(jsonDecode(raw) as Map));
      notifyListeners();
    } on FormatException {
      await prefs.remove(key);
    } on TypeError {
      await prefs.remove(key);
    }
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }

  void change(String id, int delta) {
    changed = true;
    final next = ((quantities[id] ?? 0) + delta).clamp(0, 99);
    if (next == 0) {
      quantities.remove(id);
    } else {
      quantities[id] = next;
    }
    prefs.setString(key, jsonEncode(quantities));
    notifyListeners();
  }

  void clear() {
    changed = true;
    quantities.clear();
    prefs.remove(key);
    notifyListeners();
  }
}

class CartPage extends StatefulWidget {
  const CartPage(
    this.products,
    this.cart, {
    this.api,
    this.user,
    required this.onPlaced,
    super.key,
  });
  final List<Entry> products;
  final CartController cart;
  final WasselData? api;
  final Entry? user;
  final VoidCallback onPlaced;

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final form = GlobalKey<FormState>();
  late final phone = TextEditingController(text: widget.user?.value('phone'));
  final address = TextEditingController();
  final notes = TextEditingController();
  final addressNote = TextEditingController();
  DeliveryPoint? point;
  Json? quote;
  bool delivery = false;
  bool busy = false;
  DateTime? date;
  String? fingerprint;
  String? requestId;

  @override
  void dispose() {
    phone.dispose();
    address.dispose();
    addressNote.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> location() async {
    final chosen = await Navigator.of(context).push<DeliveryPoint>(
      MaterialPageRoute(builder: (_) => LocationPage(initial: point)),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      point = chosen;
      quote = null;
    });
    final api = widget.api;
    if (api == null) return;
    await action(context, () async {
      final result = await api.call('POST', 'orders/quote', chosen.fields);
      if (mounted && identical(point, chosen)) setState(() => quote = result);
    });
  }

  Future<void> selectDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 6)),
      initialDate: date ?? now,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        date ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null || !mounted) return;
    setState(
      () =>
          date = DateTime(day.year, day.month, day.day, time.hour, time.minute),
    );
  }

  Future<void> place(List<Entry> items) async {
    if (busy || !form.currentState!.validate()) return;
    final api = widget.api;
    if (api == null) {
      widget.cart.clear();
      message(context, 'تم الطلب التجريبي');
      widget.onPlaced();
      return;
    }
    if (delivery && point == null) {
      message(context, 'حدد موقع التوصيل');
      return;
    }
    final payload = <String, dynamic>{
      'items': [
        for (final item in items)
          {'id': item.id, 'qty': widget.cart.quantities[item.id]},
      ],
      'type': delivery ? 'delivery' : 'pickup',
      'address': address.text,
      if (delivery) ...point!.fields,
      'phone': phone.text,
      'note': notes.text,
      'addrNote': addressNote.text,
      'when': date?.millisecondsSinceEpoch ?? 0,
    };
    final nextFingerprint = jsonEncode(payload);
    if (nextFingerprint != fingerprint) {
      fingerprint = nextFingerprint;
      requestId = const Uuid().v4();
    }
    setState(() => busy = true);
    try {
      await action(context, () async {
        final response = await api.call('POST', 'orders', {
          ...payload,
          'requestId': requestId,
        });
        if (!mounted) return;
        widget.cart.clear();
        message(context, 'تم إرسال طلبك · ${money(response['total'] as num)}');
        widget.onPlaced();
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.products
        .where((item) => widget.cart.quantities.containsKey(item.id))
        .toList();
    if (items.isEmpty) {
      return const Empty('سلتك فاضية', icon: Icons.shopping_bag_outlined);
    }
    final subtotal = items.fold<double>(
      0,
      (sum, item) =>
          sum + item.number('price') * widget.cart.quantities[item.id]!,
    );
    final fee = (quote?['fee'] as num?) ?? 0;
    return Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Panel(
            child: Column(
              children: [
                for (final item in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.value('name')),
                    subtitle: Text(money(item.number('price'))),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: busy
                              ? null
                              : () => widget.cart.change(item.id, -1),
                          icon: const Icon(Icons.remove),
                        ),
                        Text('${widget.cart.quantities[item.id]}'),
                        IconButton(
                          onPressed: busy
                              ? null
                              : () => widget.cart.change(item.id, 1),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.api != null) ...[
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        label: Text('استلام'),
                        icon: Icon(Icons.storefront_outlined),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text('توصيل'),
                        icon: Icon(Icons.delivery_dining),
                      ),
                    ],
                    selected: {delivery},
                    onSelectionChanged: busy
                        ? null
                        : (values) => setState(() => delivery = values.single),
                  ),
                  const SizedBox(height: 12),
                  if (delivery) ...[
                    OutlinedButton.icon(
                      onPressed: busy ? null : location,
                      icon: const Icon(Icons.location_on_outlined),
                      label: Text(
                        point == null
                            ? 'حدد الموقع على الخريطة'
                            : 'تعديل موقع التوصيل',
                      ),
                    ),
                    TextFormField(
                      controller: address,
                      decoration: const InputDecoration(
                        labelText: 'عنوان التوصيل',
                      ),
                      validator: (value) =>
                          value!.trim().isEmpty ? 'أدخل عنوان التوصيل' : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: addressNote,
                      decoration: const InputDecoration(
                        labelText: 'معلم قريب أو رقم البناء',
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                    validator: (value) =>
                        value!.trim().isEmpty ? 'أدخل رقم الهاتف' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: notes,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة للطلب',
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule),
                    title: Text(
                      date == null
                          ? 'أقرب وقت'
                          : MaterialLocalizations.of(context)
                                .formatFullDate(date!),
                    ),
                    subtitle: date == null
                        ? null
                        : Text(TimeOfDay.fromDateTime(date!).format(context)),
                    onTap: busy ? null : selectDate,
                    trailing: date == null
                        ? const Icon(Icons.edit_calendar_outlined)
                        : IconButton(
                            onPressed: () => setState(() => date = null),
                            icon: const Icon(Icons.close),
                          ),
                  ),
                  if (delivery)
                    Text(
                      quote == null
                          ? 'رسوم التوصيل تُحسب عند تحديد الموقع'
                          : 'التوصيل ${money(fee)}${quote!['kmEst'] == true ? ' تقريبًا' : ''}',
                    ),
                ],
                const SizedBox(height: 8),
                Text(
                  'المجموع ${money(subtotal + (delivery ? fee : 0))}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: busy ? null : () => place(items),
                  icon: const Icon(Icons.check),
                  label: Text(busy ? 'جارٍ إرسال الطلب' : 'تأكيد الطلب'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
