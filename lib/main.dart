import 'features/market.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/brand.dart';
import 'core/config.dart';
import 'core/ui.dart';
import 'core/wassel_data.dart';
import 'features/account.dart';
import 'features/admin.dart';
import 'features/customer.dart';
import 'features/notifications.dart';
import 'features/orders.dart';
import 'features/sign_in.dart';
import 'features/welcome.dart';

const welcomeKey = 'wassel.welcomeSeen';
typedef Startup = ({WasselData api, bool showWelcome});

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WasselApp(startup: _start()));
}

Future<Startup> _start() async {
  final splash = Future<void>.delayed(const Duration(milliseconds: 1250));
  if (!WasselConfig.configured) {
    throw const WasselException('إعدادات Firebase غير مكتملة');
  }
  await WasselConfig.initialize();
  final seen = await SharedPreferencesAsync().getBool(welcomeKey) ?? false;
  await splash;
  return (api: WasselData(WasselConfig.apiUrl), showWelcome: !seen);
}

class WasselApp extends StatelessWidget {
  const WasselApp({this.startup, super.key});
  final Future<Startup>? startup;

  static ThemeData theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: wine,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colors,
      fontFamily: 'Tajawal',
      useMaterial3: true,
      scaffoldBackgroundColor: brightness == Brightness.light
          ? canvas
          : colors.surface,
      cardTheme: CardThemeData(
        color: brightness == Brightness.light
            ? Colors.white
            : colors.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: .54)),
        ),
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
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(
            fontFamily: 'Tajawal',
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Wassel',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    home: startup == null
        ? const _StartupError()
        : FutureBuilder<Startup>(
            future: startup,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const _StartupError();
              final session = snapshot.data;
              if (session == null) return const _Splash();
              return _WelcomeGate(session);
            },
          ),
  );
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Empty('تعذر تشغيل Wassel. تأكد من إعدادات Firebase والخادم.'),
  );
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SizedBox.expand(
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: brandGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(29),
                child: Image.asset('assets/wassel-icon.png', width: 104),
              ),
              const SizedBox(height: 20),
              const Text(
                'Wassel',
                style: TextStyle(
                  color: brandCream,
                  fontSize: 48,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const DeliveryMotion(),
            ],
          ),
        ),
      ),
    ),
  );
}

class _WelcomeGate extends StatefulWidget {
  const _WelcomeGate(this.session);
  final Startup session;

  @override
  State<_WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<_WelcomeGate> {
  late bool showWelcome = widget.session.showWelcome;

  Future<void> finish() async {
    await SharedPreferencesAsync().setBool(welcomeKey, true);
    if (mounted) setState(() => showWelcome = false);
  }

  @override
  Widget build(BuildContext context) =>
      showWelcome ? WelcomePage(finish: finish) : _AuthGate(widget.session.api);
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
  late Future<Json> session = widget.api.call('GET', 'session');

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const _Splash();
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Empty(
                  describeError(snapshot.error!),
                  icon: Icons.cloud_off_rounded,
                ),
                FilledButton(
                  onPressed: () => setState(
                    () => session = widget.api.call('GET', 'session'),
                  ),
                  child: const Text('حاول مجددًا'),
                ),
                TextButton(
                  onPressed: () => action(context, widget.api.signOut),
                  child: const Text('تسجيل الخروج'),
                ),
              ],
            ),
          ),
        );
      }
      return Live<Entry?>(profile, (user) {
        if (user == null) return SignInPage(widget.api, complete: true);
        return Market(
          widget.api,
          user,
          legacy: () => _RoleHome(widget.api, user),
          key: ValueKey(user.value('role')),
        );
      });
    },
  );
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
  bool showingInbox = false;
  late final notifications = NotificationCenter(
    widget.api,
    open: () {
      if (mounted) openNotifications();
    },
    announce: (title) {
      if (mounted) message(context, title);
    },
  );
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
    notifications.start();
  }

  @override
  void dispose() {
    notifications.dispose();
    cart.dispose();
    super.dispose();
  }

  Future<void> openNotifications() async {
    if (showingInbox) return;
    showingInbox = true;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => NotificationsPage(
            inbox: notifications,
            openSection: openNotificationSection,
          ),
        ),
      );
    } finally {
      showingInbox = false;
    }
  }

  void openNotificationSection(String kind) {
    if (!mounted) return;
    final role = widget.user.value('role');
    if (kind == 'support') {
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => role == 'admin'
              ? InboxPage(widget.api)
              : ChatPage(widget.api, widget.user.id),
        ),
      );
    } else {
      setState(
        () => tab = switch (role) {
          'admin' => 0,
          'driver' => 1,
          _ => 2,
        },
      );
    }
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
        title: tab == 0 && role == 'customer' ? 'Wassel' : tabs[tab].$1,
        notifications: notifications,
        openNotifications: openNotifications,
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
    required this.notifications,
    required this.openNotifications,
    this.count = 0,
    super.key,
  });
  final String title;
  final List<(String, IconData)> tabs;
  final int index;
  final ValueChanged<int> change;
  final Widget body;
  final NotificationCenter notifications;
  final VoidCallback openNotifications;
  final int count;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 26),
      ),
      actions: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: ListenableBuilder(
            listenable: notifications,
            builder: (context, _) => IconButton.filledTonal(
              onPressed: openNotifications,
              tooltip: 'الإشعارات',
              icon: Badge(
                isLabelVisible: notifications.unread > 0,
                label: Text('${notifications.unread}'),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          ),
        ),
      ],
    ),
    body: body,
    bottomNavigationBar: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: brandGradient,
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: brandPlum.withValues(alpha: .18),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          child: Row(
            children: [
              for (final (position, tab) in tabs.indexed)
                Expanded(
                  child: Semantics(
                    selected: index == position,
                    button: true,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => change(position),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 45,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: index == position
                                      ? gold
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Center(
                                  child: Badge(
                                    isLabelVisible: tab == cartTab && count > 0,
                                    label: Text('$count'),
                                    child: Icon(
                                      tab.$2,
                                      size: 20,
                                      color: index == position
                                          ? brandPlum
                                          : brandCream,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              SizedBox(
                                width: double.infinity,
                                child: Text(
                                  tab.$1,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: index == position
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: index == position
                                        ? gold
                                        : brandCream,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
