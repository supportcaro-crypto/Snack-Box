import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'brand.dart';
import 'wassel_data.dart';

export 'brand.dart' show gold;

const wine = Color(0xff491a31);
const canvas = Color(0xfffff8ef);

String money(num value) => '${value.toStringAsFixed(2)} \$';
String describeError(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'اسم المستخدم أو كلمة المرور غير صحيحة',
      'email-already-in-use' => 'اسم المستخدم مستخدم مسبقًا',
      'weak-password' => 'كلمة المرور 6 أحرف على الأقل',
      'network-request-failed' => 'تحقق من اتصال الإنترنت',
      _ => 'تعذر تسجيل الدخول أو تحديث الحساب',
    };
  }
  if (error is WasselException) return error.message;
  if (error is TimeoutException) return 'انتهت مهلة الاتصال، حاول مجددًا';
  return 'تعذر تنفيذ العملية، تحقق من الاتصال أو الصلاحيات';
}

void message(BuildContext context, String value) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));

Future<void> action(
  BuildContext context,
  Future<void> Function() work, {
  String? success,
}) async {
  try {
    await work();
    if (success != null && context.mounted) message(context, success);
  } catch (error) {
    if (context.mounted) message(context, describeError(error));
  }
}

Future<void> openLink(BuildContext context, Uri uri) =>
    action(context, () async {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const WasselException('تعذر فتح الرابط');
      }
    });

Future<bool> confirm(BuildContext context, String title) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    ) ??
    false;

class Empty extends StatelessWidget {
  const Empty(this.text, {this.icon = Icons.inbox_outlined, super.key});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class Live<T> extends StatelessWidget {
  const Live(this.stream, this.builder, {super.key});
  final Stream<T> stream;
  final Widget Function(T data) builder;
  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
    stream: stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Empty(describeError(snapshot.error!));
      if (snapshot.connectionState == ConnectionState.waiting &&
          !snapshot.hasData) {
        return Center(
          child: DeliveryMotion(color: Theme.of(context).colorScheme.primary),
        );
      }
      return builder(snapshot.data as T);
    },
  );
}

class Panel extends StatelessWidget {
  const Panel({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}
