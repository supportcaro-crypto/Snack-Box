import 'package:material_ui/material_ui.dart';

import '../core/brand.dart';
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
    setState(() => busy = true);
    await action(context, () async {
      final api = widget.api;
      final email = WasselData.email(username.text);
      if (widget.complete) {
        await api.call('PUT', 'profile', {
          'name': name.text,
          'phone': phone.text,
        });
      } else if (registering) {
        final credential = await api.auth.createUserWithEmailAndPassword(
          email: email,
          password: password.text,
        );
        await credential.user!.updateDisplayName(name.text.trim());
        await api.call('PUT', 'profile', {
          'name': name.text,
          'phone': phone.text,
        });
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
                    const SizedBox(
                      height: 204,
                      child: BrandPhoto(
                        asset: deliveryPhoto,
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Wassel',
                            style: TextStyle(
                              color: brandCream,
                              fontSize: 42,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      widget.complete
                          ? 'كمّل حسابك'
                          : registering
                          ? 'إنشاء حساب'
                          : 'أهلاً فيك',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 14),
                    if (!creating && WasselConfig.googleSignInEnabled) ...[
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
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (value) =>
                            RegExp(r'^[a-z0-9_.]{3,20}$')
                                .hasMatch(value!.trim().toLowerCase())
                            ? null
                            : 'من 3 إلى 20 حرفًا إنجليزيًا أو رقمًا',
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'كلمة المرور',
                          prefixIcon: Icon(Icons.lock_outline),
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
                      const SizedBox(height: 10),
                    ],
                    if (creating) ...[
                      TextFormField(
                        controller: name,
                        decoration: const InputDecoration(
                          labelText: 'الاسم الكامل',
                        ),
                        validator: (value) =>
                            value!.trim().isEmpty ? 'أدخل اسمك الكامل' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم الهاتف',
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(58),
                        backgroundColor: brandRose,
                        foregroundColor: brandCream,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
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
                    const SizedBox(height: 12),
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
