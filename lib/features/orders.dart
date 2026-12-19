import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/ui.dart';
import '../core/wassel_data.dart';

const orderStatuses = {
  'new': 'جديد',
  'preparing': 'قيد التحضير',
  'ready': 'جاهز',
  'delivering': 'في الطريق',
  'delivered': 'تم التسليم',
  'cancelled': 'ملغي',
};
const activeStatuses = {'new', 'preparing', 'ready', 'delivering'};

class OrdersPage extends StatefulWidget {
  const OrdersPage(
    this.api,
    this.user,
    this.orders, {
    this.drivers,
    this.mode = '',
    super.key,
  });
  final WasselData api;
  final Entry user;
  final Stream<List<Entry>> orders;
  final Stream<List<Entry>>? drivers;
  final String mode;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  String filter = 'all';
  bool assigning = false;

  @override
  Widget build(BuildContext context) => Live(widget.orders, (orders) {
    final role = widget.user.value('role');
    final shown = orders.where((order) {
      final status = order.value('status');
      if (role == 'driver') {
        return widget.mode == 'assigned'
            ? activeStatuses.contains(status) && order.data['accepted'] != true
            : !activeStatuses.contains(status) ||
                  order.data['accepted'] == true;
      }
      return filter == 'all' ||
          (filter == 'pending'
              ? order.value('pay') == 'pending'
              : status == filter);
    });
    final now = DateTime.now();
    final today = orders.where(
      (order) => DateUtils.isSameDay(now, order.date('createdAt')),
    );
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (role == 'admin') ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'طلبات اليوم · ${today.length}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  'المبيعات · ${money(today.where((o) => o.value('status') != 'cancelled').fold<double>(0, (a, o) => a + o.number('total')))}',
                ),
                OutlinedButton.icon(
                  onPressed: assigning
                      ? null
                      : () async {
                          setState(() => assigning = true);
                          await action(context, () async {
                            final result = await widget.api.call(
                              'POST',
                              'orders/auto-assign',
                            );
                            if (context.mounted) {
                              message(
                                context,
                                'تم توزيع ${result['assigned']} طلب',
                              );
                            }
                          });
                          if (mounted) setState(() => assigning = false);
                        },
                  icon: const Icon(Icons.delivery_dining),
                  label: const Text('توزيع الطلبات على السائق الوحيد المتاح'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final option in {
                ...{'all': 'الكل', 'pending': 'بانتظار الدفع'},
                ...orderStatuses,
              }.entries)
                ChoiceChip(
                  label: Text(option.value),
                  selected: filter == option.key,
                  onSelected: (_) => setState(() => filter = option.key),
                ),
            ],
          ),
        ],
        if (shown.isEmpty)
          const Empty(
            'ما في طلبات بهالقائمة',
            icon: Icons.receipt_long_outlined,
          ),
        for (final order in shown)
          OrderCard(
            widget.api,
            widget.user,
            order,
            drivers: widget.drivers,
            key: ValueKey(order.id),
          ),
      ],
    );
  });
}

class OrderCard extends StatefulWidget {
  const OrderCard(this.api, this.user, this.order, {this.drivers, super.key});
  final WasselData api;
  final Entry user;
  final Entry order;
  final Stream<List<Entry>>? drivers;

  @override
  State<OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<OrderCard> {
  bool busy = false;

  Future<void> change(String name, [Json? fields]) async {
    if (busy) return;
    setState(() => busy = true);
    await action(context, () async {
      await widget.api.call(
        'PATCH',
        'orders/${Uri.encodeComponent(widget.order.id)}',
        {'action': name, ...?fields},
      );
    });
    if (mounted) setState(() => busy = false);
  }

  String? paymentAccount;
  bool choosingDriver = false;

  Future<void> payment() async {
    await action(context, () async {
      final config = await widget.api.call('GET', 'config');
      if (!mounted) return;
      final account = config['shamCash']?.toString() ?? '';
      if (account.isEmpty) {
        throw const WasselException('الدفع عبر شام كاش غير متاح حاليًا');
      }
      setState(() => paymentAccount = account);
    });
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final role = widget.user.value('role');
    final status = order.value('status');
    final isActive = activeStatuses.contains(status);
    final pickup = order.value('type') == 'pickup';
    final pay = order.value('pay', 'unpaid');
    final accepted = order.data['accepted'] == true;
    final labels = [
      'new',
      'preparing',
      'ready',
      if (!pickup) 'delivering',
      'delivered',
    ];
    final next = isActive && labels.contains(status)
        ? labels[labels.indexOf(status) + 1]
        : '';
    final created = order.date('createdAt');
    final when = order.date('when');
    final local = MaterialLocalizations.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  role == 'customer'
                      ? (pickup ? 'استلام من المطعم' : 'طلب توصيل')
                      : order.value('userName'),
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Chip(label: Text(orderStatuses[status] ?? status)),
            ],
          ),
          if (created != null) Text(local.formatShortDate(created)),
          if (when != null)
            Text(
              'الموعد ${local.formatShortDate(when)} · ${TimeOfDay.fromDateTime(when).format(context)}',
            ),
          for (final item in (order.data['items'] as List? ?? const []))
            Text('${item['name']} × ${item['qty']}'),
          if (!pickup && order.value('address').isNotEmpty)
            Text(order.value('address')),
          if (order.value('addrNote').isNotEmpty) Text(order.value('addrNote')),
          if (order.value('note').isNotEmpty) Text(order.value('note')),
          if (order.value('driverName').isNotEmpty)
            Text('السائق · ${order.value('driverName')}'),
          const SizedBox(height: 6),
          Text(
            '${money(order.number('total'))} · ${switch (pay) {
              'paid' => 'مدفوع',
              'pending' => 'بانتظار التحقق',
              _ => 'غير مدفوع',
            }}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (order.value('payMsg').isNotEmpty) Text(order.value('payMsg')),
          if (role == 'admin' && pay == 'pending')
            Text(
              'مرجع الدفع ${order.value('payRef')} · ${order.value('payName')}',
            ),
          Wrap(
            spacing: 7,
            runSpacing: 5,
            children: [
              if (role == 'admin' && next.isNotEmpty)
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => change('status', {'status': next}),
                  child: Text(orderStatuses[next]!),
                ),
              if (role == 'admin' &&
                  isActive &&
                  !pickup &&
                  widget.drivers != null)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => setState(() => choosingDriver = !choosingDriver),
                  child: const Text('إسناد لسائق'),
                ),
              if ((role == 'admin' && isActive) ||
                  (role == 'customer' && status == 'new'))
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (await confirm(context, 'إلغاء الطلب؟') &&
                              mounted) {
                            await change(
                              role == 'admin' ? 'status' : 'cancel',
                              {'status': 'cancelled'},
                            );
                          }
                        },
                  child: const Text('إلغاء الطلب'),
                ),
              if (role == 'customer' &&
                  pay == 'unpaid' &&
                  status != 'cancelled')
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : paymentAccount == null
                      ? payment
                      : () => setState(() => paymentAccount = null),
                  child: const Text('الدفع عبر شام كاش'),
                ),
              if (role == 'admin' && pay == 'pending') ...[
                FilledButton(
                  onPressed: busy ? null : () => change('confirm-payment'),
                  child: const Text('تأكيد الدفع'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => change('reject-payment'),
                  child: const Text('رفض الدفع'),
                ),
              ],
              if (role == 'driver' && isActive && !accepted)
                FilledButton(
                  onPressed: busy ? null : () => change('accept'),
                  child: const Text('استلام الطلب'),
                ),
              if (role == 'driver' && accepted && status == 'ready')
                FilledButton(
                  onPressed: busy ? null : () => change('start'),
                  child: const Text('بدء التوصيل'),
                ),
              if (role == 'driver' &&
                  accepted &&
                  ['ready', 'delivering'].contains(status)) ...[
                FilledButton(
                  onPressed: busy ? null : () => change('deliver'),
                  child: const Text('تم التسليم'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => change('release'),
                  child: const Text('إعادة للإدارة'),
                ),
              ],
              if (role != 'customer' && order.value('phone').isNotEmpty)
                TextButton.icon(
                  onPressed: () => openLink(
                    context,
                    Uri(scheme: 'tel', path: order.value('phone')),
                  ),
                  icon: const Icon(Icons.call),
                  label: const Text('اتصال'),
                ),
              if (role != 'customer' && !pickup)
                TextButton.icon(
                  onPressed: () => openLink(
                    context,
                    Uri.https('www.google.com', '/maps/dir/', {
                      'api': '1',
                      'destination': order.number('lat') == 0
                          ? order.value('address')
                          : '${order.number('lat')},${order.number('lng')}',
                    }),
                  ),
                  icon: const Icon(Icons.directions),
                  label: const Text('توجيه'),
                ),
            ],
          ),
          if (choosingDriver &&
              role == 'admin' &&
              isActive &&
              !pickup &&
              widget.drivers != null)
            Live(
              widget.drivers!,
              (drivers) => Column(
                children: [
                  for (final d in [
                    const Entry('', {'name': 'بدون سائق'}),
                    ...drivers.where((d) => d.enabled('online')),
                  ])
                    ListTile(
                      leading: const Icon(Icons.delivery_dining),
                      title: Text(d.value('name')),
                      onTap: busy
                          ? null
                          : () {
                              setState(() => choosingDriver = false);
                              change('assign', {'driverId': d.id});
                            },
                    ),
                ],
              ),
            ),
          if (paymentAccount != null &&
              role == 'customer' &&
              pay == 'unpaid' &&
              status != 'cancelled')
            _PaymentForm(
              paymentAccount!,
              order.number('total'),
              busy ? null : (fields) => change('payment', fields),
            ),
        ],
      ),
    );
  }
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm(this.account, this.total, this.submit);
  final ValueChanged<Json>? submit;
  final String account;
  final double total;
  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final form = GlobalKey<FormState>();
  final reference = TextEditingController();
  final payer = TextEditingController();

  @override
  void dispose() {
    reference.dispose();
    payer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text('حوّل ${money(widget.total)} إلى الحساب التالي باسمك.'),
        SelectableText(widget.account, textDirection: TextDirection.ltr),
        TextButton.icon(
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: widget.account)),
          icon: const Icon(Icons.copy),
          label: const Text('نسخ الرقم'),
        ),
        TextFormField(
          controller: reference,
          decoration: const InputDecoration(labelText: 'رقم العملية'),
          validator: (value) =>
              value!.trim().length < 4 ? 'أدخل رقم العملية' : null,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: payer,
          decoration: const InputDecoration(
            labelText: 'اسم المحوّل إذا كان مختلفًا',
          ),
        ),
        FilledButton(
          onPressed: widget.submit == null
              ? null
              : () {
                  if (form.currentState!.validate()) {
                    widget.submit!({'ref': reference.text, 'name': payer.text});
                  }
                },
          child: const Text('إرسال للتحقق'),
        ),
      ],
    ),
  );
}

class EarningsPage extends StatefulWidget {
  const EarningsPage(this.orders, this.user, {super.key});
  final Stream<List<Entry>> orders;
  final Entry user;
  @override
  State<EarningsPage> createState() => _EarningsPageState();
}

class _EarningsPageState extends State<EarningsPage> {
  int days = 1;
  @override
  Widget build(BuildContext context) => Live(widget.orders, (orders) {
    final now = DateUtils.dateOnly(DateTime.now());
    final start = now.subtract(Duration(days: days - 1));
    final delivered = orders
        .where((o) => o.value('status') == 'delivered')
        .toList();
    DateTime deliveredAt(Entry o) =>
        o.date('deliveredAt') ?? o.date('createdAt') ?? now;
    final period = delivered.where(
      (o) => days == 0 || !deliveredAt(o).isBefore(start),
    );
    final earnings = period.fold<double>(0, (sum, o) => sum + o.number('fee'));
    final cash = delivered
        .where(
          (o) =>
              o.value('pay') != 'paid' &&
              deliveredAt(o).millisecondsSinceEpoch >
                  widget.user.number('settledAt'),
        )
        .fold<double>(0, (sum, o) => sum + o.number('total'));
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final option in {
              1: 'اليوم',
              7: '٧ أيام',
              30: '٣٠ يوم',
              0: 'الكل',
            }.entries)
              ChoiceChip(
                label: Text(option.value),
                selected: days == option.key,
                onSelected: (_) => setState(() => days = option.key),
              ),
          ],
        ),
        Panel(
          child: ListTile(
            title: const Text('أرباح التوصيل'),
            subtitle: Text('${period.length} طلب'),
            trailing: Text(money(earnings)),
          ),
        ),
        Panel(
          child: ListTile(
            title: const Text('العهدة النقدية'),
            trailing: Text(money(cash)),
          ),
        ),
      ],
    );
  });
}
