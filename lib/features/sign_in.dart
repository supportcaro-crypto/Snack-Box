import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/app_role.dart';
import 'identity.dart';
import '../core/roles.dart';
import '../core/config.dart';
import '../core/ui.dart';
import '../core/wassel_data.dart';

class SignInPage extends StatefulWidget {
  const SignInPage(this.api, {this.complete = false, super.key});
  final WasselData api;
  final bool complete;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final username = TextEditingController();
  final password = TextEditingController();
  late final name = TextEditingController(
    text: widget.complete ? widget.api.auth.currentUser?.displayName : null,
  );
  final phone = TextEditingController();
  final form = GlobalKey<FormState>();
  bool registering = false;
  String role = appRole == 'admin' ? 'customer' : (appRole ?? 'customer');
  final identity = GlobalKey<IdentityFieldsState>();
  bool obscured = true;
  bool busy = false;

  @override
  void dispose() {
    for (final field in [username, password, name, phone]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    final application = role != 'customer' && (registering || widget.complete)
        ? identity.currentState!.payload(name.text.trim())
        : null;
    if (role != 'customer' &&
        (registering || widget.complete) &&
        application == null) {
      return;
    }
    setState(() => busy = true);
    await action(context, () async {
      final api = widget.api;
      final email = WasselData.email(username.text);
      if (registering || widget.complete) {
        final messenger = ScaffoldMessenger.of(context);

        final profile = {'name': name.text.trim(), 'phone': phone.text.trim()};
        if (registering) {
          final credential = await api.auth.createUserWithEmailAndPassword(
            email: email,
            password: password.text,
          );
          await credential.user!.updateDisplayName(profile['name']);
        }
        await api.call('PUT', 'profile', profile);
        if (application != null) {
          try {
            await api.call('POST', 'market/request', application);
          } catch (error) {
            if (messenger.mounted) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'تعذّر إرسال طلب الاعتماد. راجعه من حسابي. ${describeError(error)}',
                  ),
                ),
              );
            }
          }
        }
      } else {
        await api.auth.signInWithEmailAndPassword(
          email: email,
          password: password.text,
        );
      }
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> signInWithGoogle() async {
    setState(() => busy = true);
    await action(context, widget.api.signInWithGoogle);
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final creating = registering || widget.complete;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: const [
                            BoxShadow(color: gold, offset: Offset(0, 5)),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(25),
                          child: Image.asset(
                            'assets/wassel-icon.png',
                            width: 92,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'وصّل',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            widget.complete
                                ? 'كمّل حسابك'
                                : registering
                                ? 'إنشاء حساب'
                                : 'أهلاً فيك',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 14),
                          if (!creating &&
                              WasselConfig.googleSignInEnabled) ...[
                            OutlinedButton.icon(
                              onPressed: busy ? null : signInWithGoogle,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 49),
                              ),
                              icon: const Text(
                                'G',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              label: const Text('تسجيل الدخول باستخدام Google'),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (!widget.complete) ...[
                            TextFormField(
                              controller: username,
                              textDirection: TextDirection.ltr,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'اسم المستخدم بالإنجليزية',
                                prefixIcon: Padding(
                                  padding: EdgeInsets.all(13),
                                  child: LineIcon('user'),
                                ),
                              ),
                              validator: (value) =>
                                  RegExp(r'^[a-z0-9_.]{3,20}$')
                                      .hasMatch(value!.trim().toLowerCase())
                                  ? null
                                  : 'من 3 إلى 20 حرفًا إنجليزيًا أو رقمًا',
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: password,
                              obscureText: obscured,
                              decoration: InputDecoration(
                                labelText: 'كلمة المرور',
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.all(13),
                                  child: LineIcon('lock'),
                                ),
                                suffixIcon: IconButton(
                                  tooltip: obscured
                                      ? 'إظهار كلمة المرور'
                                      : 'إخفاء كلمة المرور',
                                  icon: Icon(
                                    obscured
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () =>
                                      setState(() => obscured = !obscured),
                                ),
                              ),
                              validator: (value) => value!.length < 6
                                  ? 'كلمة المرور 6 أحرف على الأقل'
                                  : null,
                              onFieldSubmitted: creating
                                  ? null
                                  : (_) {
                                      if (!busy) submit();
                                    },
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (creating) ...[
                            TextFormField(
                              controller: name,
                              decoration: const InputDecoration(
                                labelText: 'الاسم الكامل',
                                prefixIcon: Padding(
                                  padding: EdgeInsets.all(13),
                                  child: LineIcon('user'),
                                ),
                              ),
                              validator: (value) => value!.trim().isEmpty
                                  ? 'أدخل اسمك الكامل'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: phone,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'رقم الهاتف',
                                prefixIcon: Padding(
                                  padding: EdgeInsets.all(13),
                                  child: LineIcon('phone'),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (appRole == null)
                              const Text(
                                'نوع الحساب',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            if (appRole == null)
                              RoleOptions(
                                role,
                                busy ? null : (k) => setState(() => role = k),
                                includeCustomer: true,
                              ),
                            if (role != 'customer')
                              IdentityFields(
                                key: identity,
                                role: role,
                                busy: busy,
                              ),
                            const SizedBox(height: 14),
                          ],
                          FilledButton(
                            onPressed: busy ? null : submit,
                            child: Text(
                              busy
                                  ? 'جارٍ التحميل'
                                  : widget.complete
                                  ? 'إكمال الحساب'
                                  : registering
                                  ? 'إنشاء حساب'
                                  : 'تسجيل الدخول',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (appRole != 'admin' || widget.complete)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: busy
                            ? null
                            : widget.complete
                            ? widget.api.signOut
                            : () => setState(() => registering = !registering),
                        child: Text(
                          widget.complete
                              ? 'تسجيل الخروج'
                              : registering
                              ? 'عندي حساب'
                              : 'إنشاء حساب جديد',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
