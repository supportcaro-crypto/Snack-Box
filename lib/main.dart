import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config.dart';
import 'core/ui.dart';
import 'core/wassel_data.dart';
import 'features/account.dart';
import 'features/admin.dart';
import 'features/customer.dart';
import 'features/orders.dart';
import 'features/sign_in.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  WasselData? api;
  Object? startupError;
  if (WasselConfig.declared) {
    try {
      if (!WasselConfig.configured) {
        throw const WasselException('إعدادات Firebase غير مكتملة');
      }
      await WasselConfig.initialize();
      api = WasselData(WasselConfig.apiUrl);
    } catch (error) {
      startupError = error;
    }
  }
  runApp(WasselApp(api: api, startupError: startupError));
}

class WasselApp extends StatelessWidget {
  const WasselApp({this.api, this.startupError, super.key});
  final WasselData? api;
  final Object? startupError;

  static ThemeData theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: wine,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colors,
      useMaterial3: true,
      scaffoldBackgroundColor: brightness == Brightness.light
          ? canvas
          : colors.surface,
      cardTheme: CardThemeData(
        color: brightness == Brightness.light
            ? Colors.white
            : colors.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Wassel (وصّل)',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    home: startupError != null
        ? const Scaffold(
            body: Empty('تعذر تشغيل وصّل. تأكد من إعدادات Firebase والخادم.'),
          )
        : api == null
        ? const DemoPage()
        : _AuthGate(api!),
  );
}

class _AuthGate extends StatefulWidget {
  const _AuthGate(this.api);
  final WasselData api;
  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late final auth = widget.api.auth.authStateChanges();

  @override
  void dispose() {
    widget.api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Live<User?>(
    auth,
    (user) => user == null
        ? SignInPage(widget.api)
        : _Session(widget.api, user.uid, key: ValueKey(user.uid)),
  );
}

class _Session extends StatefulWidget {
  const _Session(this.api, this.uid, {super.key});
  final WasselData api;
  final String uid;
  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  late final profile = widget.api.profile(widget.uid);
  @override
  Widget build(BuildContext context) => Live<Entry?>(profile, (user) {
    if (user == null) return SignInPage(widget.api, complete: true);
    return _RoleHome(widget.api, user, key: ValueKey(user.value('role')));
  });
}

const menuTab = ('القائمة', Icons.restaurant_menu);
const cartTab = ('السلة', Icons.shopping_bag_outlined);
const ordersTab = ('طلباتي', Icons.receipt_long_outlined);
const accountTab = ('حسابي', Icons.person_outline);

class _RoleHome extends StatefulWidget {
  const _RoleHome(this.api, this.user, {super.key});
  final WasselData api;
  final Entry user;
  @override
  State<_RoleHome> createState() => _RoleHomeState();
}

class _RoleHomeState extends State<_RoleHome> {
  int tab = 0;
  late final cart = CartController(widget.user.id);
  late final products = widget.api.products();
  late final cartProducts = widget.api.products();
  late final orders = widget.api.orders(widget.user);
  late final secondaryOrders = widget.api.orders(widget.user);
  late final earnings = widget.api.orders(widget.user);
  late final drivers = widget.api.drivers();
  late final hours = widget.api.setting('hours');
  late final delivery = widget.api.setting('delivery');

  @override
  void initState() {
    super.initState();
    if (widget.user.value('role') == 'customer') cart.restore();
  }

  @override
  void dispose() {
    cart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.user.value('role');
    final api = widget.api;
    final user = widget.user;
    final account = AccountPage(api, user);
    final tabs = switch (role) {
      'admin' => const [
        ('الطلبات', Icons.receipt_long_outlined),
        ('المنتجات', Icons.restaurant_menu),
        ('السائقون', Icons.delivery_dining),
        ('الإعدادات', Icons.settings_outlined),
        accountTab,
      ],
      'driver' => const [
        ('المسندة', Icons.local_shipping_outlined),
        ordersTab,
        ('أرباحي', Icons.payments_outlined),
        accountTab,
      ],
      _ => const [menuTab, cartTab, ordersTab, accountTab],
    };
    void placed() => setState(() => tab = 2);
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) => WasselScaffold(
        title: tab == 0 && role == 'customer' ? 'Wassel | وصّل' : tabs[tab].$1,
        tabs: tabs,
        count: cart.quantities.values.fold(0, (a, b) => a + b),
        index: tab,
        change: (index) => setState(() => tab = index),
        body: switch (role) {
          'admin' => IndexedStack(
            index: tab,
            children: [
              OrdersPage(api, user, orders, drivers: drivers),
              ProductsPage(api, products),
              DriversPage(api, drivers, secondaryOrders),
              StoreSettingsPage(api, hours, delivery),
              account,
            ],
          ),
          'driver' => IndexedStack(
            index: tab,
            children: [
              OrdersPage(api, user, orders, mode: 'assigned'),
              OrdersPage(api, user, secondaryOrders),
              EarningsPage(earnings, user),
              account,
            ],
          ),
          _ => IndexedStack(
            index: tab,
            children: [
              Live(
                products,
                (items) => CustomerMenu(items, cart.quantities, cart.change),
              ),
              Live(
                cartProducts,
                (items) => CartPage(
                  items,
                  cart,
                  api: api,
                  user: user,
                  onPlaced: placed,
                ),
              ),
              OrdersPage(api, user, orders),
              account,
            ],
          ),
        },
      ),
    );
  }
}

class WasselScaffold extends StatelessWidget {
  const WasselScaffold({
    required this.title,
    required this.tabs,
    required this.index,
    required this.change,
    required this.body,
    this.count = 0,
    this.demo = false,
    super.key,
  });
  final String title;
  final List<(String, IconData)> tabs;
  final int index;
  final ValueChanged<int> change;
  final Widget body;
  final int count;
  final bool demo;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      actions: [
        if (demo)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 15),
            child: Chip(label: Text('وضع التجربة')),
          ),
      ],
    ),
    body: body,
    bottomNavigationBar: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: change,
      destinations: [
        for (final tab in tabs)
          NavigationDestination(
            icon: tab == cartTab && count > 0
                ? Badge(label: Text('$count'), child: Icon(tab.$2))
                : Icon(tab.$2),
            label: tab.$1,
          ),
      ],
    ),
  );
}

class DemoPage extends StatefulWidget {
  const DemoPage({super.key});
  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final cart = CartController('demo');
  int tab = 0;
  int placed = 0;
  @override
  void initState() {
    super.initState();
    cart.restore();
  }

  @override
  void dispose() {
    cart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cart,
    builder: (context, _) => WasselScaffold(
      title: 'Wassel | وصّل',
      demo: true,
      tabs: const [menuTab, cartTab, ordersTab],
      index: tab,
      change: (value) => setState(() => tab = value),
      count: cart.quantities.values.fold(0, (a, b) => a + b),
      body: IndexedStack(
        index: tab,
        children: [
          CustomerMenu(demoProducts, cart.quantities, cart.change, demo: true),
          CartPage(
            demoProducts,
            cart,
            onPlaced: () => setState(() {
              placed++;
              tab = 2;
            }),
          ),
          Empty(
            placed == 0
                ? 'ما في طلبات تجريبية بعد'
                : 'تم إرسال $placed طلب تجريبي',
            icon: Icons.receipt_long_outlined,
          ),
        ],
      ),
    ),
  );
}
