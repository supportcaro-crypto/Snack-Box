import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../core/wassel_data.dart';

const identityLabels = {
  'front': 'الوجه الأمامي للهوية',
  'selfie': 'صورة لوجهك وأنت تمسك الوجه الأمامي للهوية',
};

String workplaceLabel(String? role) =>
    role == 'restaurant' ? 'صورة المتجر' : 'صورة الدراجة';

class IdentityFields extends StatefulWidget {
  const IdentityFields({this.role, this.busy = false, super.key});

  final String? role;
  final bool busy;

  @override
  State<IdentityFields> createState() => IdentityFieldsState();
}

class IdentityFieldsState extends State<IdentityFields> {
  final shop = TextEditingController();
  final handle = TextEditingController();
  final photos = <String, Uint8List>{};
  bool agreed = false;

  @override
  void dispose() {
    shop.dispose();
    handle.dispose();
    super.dispose();
  }

  Json? payload(String fullName) {
    final role = widget.role;
    if (identityLabels.keys.any((key) => !photos.containsKey(key)) ||
        (role != null && !photos.containsKey('workplace'))) {
      message(context, 'أرفق جميع الصور المطلوبة');
      return null;
    }
    if (role == 'restaurant' &&
        (shop.text.trim().isEmpty ||
            !RegExp(r'^[a-zA-Z0-9_.]{3,20}$').hasMatch(handle.text.trim()) ||
            !agreed)) {
      message(context, 'أكمل اسم المتجر واسم المستخدم ووافق على العمولة');
      return null;
    }
    return {
      if (role != null) ...{
        'role': role,
        'fullName': fullName,
        'workplace': base64Encode(photos['workplace']!),
      },
      if (role == 'restaurant') ...{
        'restaurantName': shop.text.trim(),
        'username': handle.text.trim(),
        'agreedCommission': agreed,
      },
      for (final key in identityLabels.keys) key: base64Encode(photos[key]!),
    };
  }

  Future<void> pick(String key) async {
    await action(context, () async {
      final file = await ImagePicker().pickImage(
        source: key == 'selfie' ? ImageSource.camera : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 70,
        requestFullMetadata: false,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 360000) {
        throw const WasselException(
          'حجم الصورة كبير. اختر صورة أصغر من 360 كيلوبايت',
        );
      }
      if (mounted) setState(() => photos[key] = bytes);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      if (widget.role == 'restaurant') ...[
        TextField(
          controller: shop,
          enabled: !widget.busy,
          maxLength: 70,
          decoration: const InputDecoration(labelText: 'اسم المتجر'),
        ),
        TextField(
          controller: handle,
          enabled: !widget.busy,
          textDirection: TextDirection.ltr,
          autocorrect: false,
          maxLength: 20,
          decoration: const InputDecoration(
            labelText: 'اسم المستخدم للمطعم',
            helperText: 'اسم بالإنجليزية يستطيع الزبائن البحث عنه',
          ),
        ),
        CheckboxListTile(
          value: agreed,
          onChanged: widget.busy
              ? null
              : (value) => setState(() => agreed = value == true),
          title: const Text('أوافق على خصم عمولة وصّل من مبيعات المتجر'),
        ),
      ],
      const Text('تطّلع الإدارة على الصور لمراجعة طلبك.'),
      for (final entry in {
        if (widget.role != null) 'workplace': workplaceLabel(widget.role),
        ...identityLabels,
      }.entries)
        OutlinedButton.icon(
          onPressed: widget.busy ? null : () => pick(entry.key),
          icon: Icon(
            photos.containsKey(entry.key)
                ? Icons.check_circle_outline
                : Icons.add_a_photo_outlined,
          ),
          label: Text(entry.value),
        ),
    ],
  );
}

class IdentityPage extends StatefulWidget {
  const IdentityPage(this.api, this.name, {this.role, super.key});
  final WasselData api;
  final String name;
  final String? role;

  @override
  State<IdentityPage> createState() => _IdentityPageState();
}

class _IdentityPageState extends State<IdentityPage> {
  final fields = GlobalKey<IdentityFieldsState>();
  late final name = TextEditingController(text: widget.name);
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (widget.role != null && name.text.trim().isEmpty) {
      message(context, 'أدخل اسمك الكامل');
      return;
    }
    final payload = fields.currentState!.payload(name.text.trim());
    if (payload == null) return;
    setState(() => busy = true);
    await action(context, () async {
      await widget.api.call(
        'POST',
        widget.role == null ? 'market/identity' : 'market/request',
        payload,
      );
      if (mounted) Navigator.pop(context, true);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.role == null ? 'توثيق الهوية' : 'طلب اعتماد الحساب'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.role != null)
          TextField(
            controller: name,
            enabled: !busy,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'الاسم الكامل'),
          ),
        IdentityFields(key: fields, role: widget.role, busy: busy),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : submit,
          child: const Text('إرسال للمراجعة'),
        ),
      ],
    ),
  );
}
