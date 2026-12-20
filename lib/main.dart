import 'features/market.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/brand.dart';
import 'core/app_role.dart';
import 'core/roles.dart';
import 'core/appearance.dart';
import 'core/config.dart';
import 'core/ui.dart';
import 'core/wassel_data.dart';
import 'features/account.dart';
import 'features/sign_in.dart';
import 'features/welcome.dart';

const welcomeKey = 'wassel.welcomeSeen';
typedef Startup = ({WasselData api, bool showWelcome});

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await restoreAppearance();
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
  return (
    api: WasselData(WasselConfig.apiUrl),
    showWelcome: !seen && (appRole == null || appRole == 'customer'),
  );
}

class WasselApp extends StatelessWidget {
  const WasselApp({this.startup, super.key});
  final Future<Startup>? startup;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: appearance,
    builder: (_, mode, _) => MaterialApp(
      themeMode: mode,
      title: appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: snackTheme(Brightness.light),
      darkTheme: snackTheme(Brightness.dark),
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
        decoration: const BoxDecoration(color: gold),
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
                'وصّل',
                style: TextStyle(
                  color: navy,
                  fontSize: 48,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const DeliveryMotion(color: navy),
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
        final role = user.value('role');
        final target = appRole;
        if (target == null || target == role) {
          return Market(widget.api, user, key: ValueKey(role));
        }
        final awaitingPartner =
            role == 'customer' && ['restaurant', 'driver'].contains(target);
        return Scaffold(
          appBar: AppBar(title: Text(awaitingPartner ? 'حسابي' : appName)),
          body: awaitingPartner
              ? AccountPage(widget.api, user)
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('هذه النسخة مخصصة لحسابات ${roles[target]}'),
                      TextButton(
                        onPressed: widget.api.signOut,
                        child: const Text('تسجيل الخروج'),
                      ),
                    ],
                  ),
                ),
        );
      });
    },
  );
}
