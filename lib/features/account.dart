import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'photos.dart';
import 'identity.dart';
import '../core/app_role.dart';

import '../core/ui.dart';
import '../core/appearance.dart';
import '../core/icons.dart';
import '../core/roles.dart';
import '../core/wassel_data.dart';

Future<String?> chooseImage(WasselData api, String kind) async {
  final body = await pickPhoto();
  if (body == null) return null;
  final response = await api.call('POST', 'uploads/$kind', {
    'image': base64Encode(body),
  });
  return response['url'] as String?;
}

class AccountPage extends StatefulWidget {
  const AccountPage(this.api, this.user, {super.key});
  final WasselData api;
  final Entry user;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool busy = false;
  String requested = appRole == 'driver' ? 'driver' : 'restaurant';

  Future<void> run(Future<void> Function() work, {String? success}) async {
    if (busy) return;
    setState(() => busy = true);
    await action(context, work, success: success);
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final api = widget.api;
    final role = user.value('role');
    final photo = user.value('photo');
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Panel(
          child: Column(
            children: [
              CircleAvatar(
                radius: 36,
                foregroundImage: photo.isEmpty ? null : NetworkImage(photo),
                onForegroundImageError: photo.isEmpty ? null : (_, _) {},
                child: const Icon(Icons.person_outline, size: 36),
              ),
              if (busy) const LinearProgressIndicator(),
              const SizedBox(height: 10),
              Text(
                user.value('name', user.value('username')),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(
                roles[role] ?? role,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (user.value('username').isNotEmpty)
                Text(user.value('username'), textDirection: TextDirection.ltr),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            final url = await chooseImage(api, 'profile');
                            if (context.mounted && url != null) {
                              message(context, 'تم حفظ الصورة الشخصية');
                            }
                          }),
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      photo.isEmpty ? 'إضافة صورة شخصية' : 'تغيير الصورة',
                    ),
                  ),
                  if (photo.isNotEmpty)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => run(() async {
                              await api.call('DELETE', 'profile/photo');
                            }),
                      child: const Text('حذف الصورة'),
                    ),
                ],
              ),
            ],
          ),
        ),
        Card(
          child: SwitchListTile(
            secondary: LineIcon(
              appearance.value == ThemeMode.dark ? 'moon' : 'sun',
            ),
            title: const Text('الوضع الداكن'),
            value: appearance.value == ThemeMode.dark,
            onChanged: busy ? null : (dark) => run(() => setDark(dark)),
          ),
        ),
        if (role == 'customer' && (appRole == null || appRole == 'customer'))
          Card(
            child: ListTile(
              leading: const LineIcon('lock'),
              title: const Text('توثيق الهوية'),
              subtitle: Text(switch (user.value('identityStatus')) {
                'approved' => 'الهوية موثقة',
                'pending' => 'قيد المراجعة',
                'rejected' => 'لم تتم الموافقة. يمكنك تقديم الصور مجدداً',
                _ => 'وثّق هويتك لتتمكن من الشراء',
              }),
              onTap:
                  ['approved', 'pending'].contains(user.value('identityStatus'))
                  ? null
                  : () => Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => IdentityPage(api, user.value('name')),
                      ),
                    ),
            ),
          ),
        if (role == 'customer' && appRole != 'customer')
          Card(
            child:
                user.value('request').isNotEmpty &&
                    user.value('identityStatus') == 'pending'
                ? ListTile(
                    leading: const LineIcon('clock'),
                    title: Text(
                      'طلب اعتماد ${roles[user.value('request')]} قيد المراجعة',
                    ),
                  )
                : ExpansionTile(
                    leading: const LineIcon('shop'),
                    title: const Text('العمل مع وصّل'),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (appRole == null)
                        RoleOptions(
                          requested,
                          busy
                              ? null
                              : (value) => setState(() => requested = value),
                        ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed:
                            busy || user.value('identityStatus') == 'pending'
                            ? null
                            : () => Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => IdentityPage(
                                    api,
                                    user.value('name'),
                                    role: requested,
                                  ),
                                ),
                              ),
                        child: const Text('إرسال طلب الاعتماد'),
                      ),
                    ],
                  ),
          ),
        Panel(
          child: Column(
            children: [
              ListTile(
                leading: const LineIcon('edit'),
                title: const Text('بيانات الحساب'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => _ProfilePage(api, user)),
                ),
              ),
              ListTile(
                leading: const LineIcon('chat'),
                title: const Text('الدعم'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => role == 'admin'
                        ? InboxPage(api)
                        : ChatPage(api, user.id),
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: const LineIcon('power'),
                title: const Text('تسجيل الخروج'),
                onTap: () => action(context, () async {
                  if (await confirm(context, 'تسجيل الخروج من Wassel؟')) {
                    await api.signOut();
                  }
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage(this.api, this.user);
  final WasselData api;
  final Entry user;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  late final name = TextEditingController(text: widget.user.value('name'));
  late final username = TextEditingController(
    text: widget.user.value('username'),
  );
  late final phone = TextEditingController(text: widget.user.value('phone'));
  late final vehicle = TextEditingController(
    text: widget.user.value('vehicle'),
  );
  final currentPassword = TextEditingController();
  final newPassword = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    for (final field in [
      name,
      username,
      phone,
      vehicle,
      currentPassword,
      newPassword,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    setState(() => busy = true);
    await action(context, () async {
      final api = widget.api;
      final user = api.auth.currentUser!;
      final nextName = username.text.trim().toLowerCase();
      final changeUsername =
          api.usesUsernamePassword && nextName != widget.user.value('username');
      if (name.text.trim().isEmpty) {
        throw const WasselException('أدخل اسمك الكامل');
      }
      if (changeUsername && !RegExp(r'^[a-z0-9_.]{3,20}$').hasMatch(nextName)) {
        throw const WasselException(
          'أدخل اسم مستخدم من 3 إلى 20 حرفًا إنجليزيًا أو رقمًا',
        );
      }
      if (newPassword.text.isNotEmpty && newPassword.text.length < 6) {
        throw const WasselException('كلمة المرور 6 أحرف على الأقل');
      }
      if (changeUsername || newPassword.text.isNotEmpty) {
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: user.email!,
            password: currentPassword.text,
          ),
        );
        await user.getIdToken(true);
      }
      if (newPassword.text.isNotEmpty) {
        await user.updatePassword(newPassword.text);
      }
      if (changeUsername) {
        await api.call('PATCH', 'profile/username', {'username': nextName});
        await user.reload();
      }
      await api.call('PUT', 'profile', {
        'name': name.text,
        'phone': phone.text,
        'vehicle': vehicle.text,
      });
      if (mounted) Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('بيانات الحساب')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final field in <(TextEditingController, String, bool)>[
          (name, 'الاسم الكامل', false),
          if (widget.api.usesUsernamePassword)
            (username, 'اسم المستخدم', false),
          (phone, 'رقم الهاتف', false),
          if (widget.user.value('role') == 'driver')
            (vehicle, 'نوع المركبة أو رقم اللوحة', false),
          if (widget.api.usesUsernamePassword) ...[
            (currentPassword, 'كلمة المرور الحالية', true),
            (newPassword, 'كلمة مرور جديدة', true),
          ],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: field.$1,
              obscureText: field.$3,
              keyboardType: field.$1 == phone
                  ? TextInputType.phone
                  : TextInputType.text,
              decoration: InputDecoration(
                labelText: field.$2,
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(13),
                  child: LineIcon(
                    field.$3
                        ? 'lock'
                        : field.$1 == phone
                        ? 'phone'
                        : field.$1 == vehicle
                        ? 'bike'
                        : 'user',
                  ),
                ),
              ),
            ),
          ),
        FilledButton(onPressed: busy ? null : save, child: const Text('حفظ')),
      ],
    ),
  );
}

class InboxPage extends StatelessWidget {
  InboxPage(this.api, {super.key}) : chats = api.chats();
  final WasselData api;
  final Stream<List<Entry>> chats;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('محادثات الدعم')),
    body: Live(
      chats,
      (items) => items.isEmpty
          ? const Empty('لا توجد محادثات')
          : ListView(
              children: [
                for (final chat in items)
                  ListTile(
                    title: Text(chat.value('name', 'محادثة')),
                    subtitle: Text(
                      chat.value('lastMsg'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: chat.number('unreadAdmin') > 0
                        ? Badge(label: Text(chat.value('unreadAdmin')))
                        : null,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatPage(api, chat.id, admin: true),
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );
}

class ChatPage extends StatefulWidget {
  const ChatPage(this.api, this.uid, {this.admin = false, super.key});
  final WasselData api;
  final String uid;
  final bool admin;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final input = TextEditingController();
  late final messages = widget.api.messages(widget.uid);
  bool sending = false;
  String? latest;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (sending || text.isEmpty) return;
    setState(() => sending = true);
    await action(context, () async {
      await widget.api.call(
        'POST',
        'support/${Uri.encodeComponent(widget.uid)}/messages',
        {'text': text},
      );
      if (mounted && input.text.trim() == text) input.clear();
    });
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الدعم')),
    body: Column(
      children: [
        Expanded(
          child: Live(messages, (items) {
            if (items.isEmpty) {
              return const Empty(
                'ابدأ محادثة مع فريق الدعم',
                icon: Icons.chat_bubble_outline,
              );
            }
            if (latest != items.first.id) {
              latest = items.first.id;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  action(context, () async {
                    await widget.api.call(
                      'PATCH',
                      'support/${Uri.encodeComponent(widget.uid)}/read',
                    );
                  });
                }
              });
            }
            return ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final mine = (item.value('from') == 'admin') == widget.admin;
                return Align(
                  alignment: mine
                      ? AlignmentDirectional.centerStart
                      : AlignmentDirectional.centerEnd,
                  child: Card(
                    color: mine
                        ? Theme.of(context).colorScheme.primaryContainer
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(item.value('text')),
                    ),
                  ),
                );
              },
            );
          }),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      hintText: 'اكتب رسالتك',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: sending ? null : send,
                  icon: const Icon(Icons.send),
                  tooltip: 'إرسال',
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
