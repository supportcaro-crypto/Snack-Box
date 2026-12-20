import 'dart:convert';
import 'dart:typed_data';

import '../core/ui.dart';
import 'photos.dart';

import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/wassel_data.dart';

String digits(String input) => input.trim().replaceAllMapped(
  RegExp('[٠-٩۰-۹]'),
  (m) => (m[0]!.codeUnitAt(0) % 16).toString(),
);

String syp(dynamic n) =>
    '${n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+($|\D))'), (m) => '${m[1]},')} ل.س';

enum InputKind { plain, optional, amount, fee, percent, reference, wallet }

class Field {
  const Field(
    this.key,
    this.label,
    this.icon, {
    this.initial = '',
    this.kind = InputKind.plain,
    this.limit = 100,
  });
  final String key, label, icon, initial;
  final InputKind kind;
  final int limit;
  bool get numeric => [
    InputKind.amount,
    InputKind.fee,
    InputKind.reference,
    InputKind.percent,
  ].contains(kind);
  String clean(String raw) => numeric
      ? digits(raw).replaceAll('٫', '.').replaceAll(',', '.')
      : raw.trim();
  String? validate(String? raw) {
    final value = clean(raw ?? '');
    if (value.isEmpty && kind != InputKind.optional) return 'هذا الحقل مطلوب';
    if (value.length > limit) return 'الحد الأقصى $limit حرفًا';
    if (kind == InputKind.amount || kind == InputKind.fee) {
      final n = int.tryParse(value);
      if (n == null ||
          !RegExp(r'^\d+$').hasMatch(value) ||
          n < (kind == InputKind.fee ? 0 : 1) ||
          n > 100000000) {
        return 'أدخل مبلغًا صحيحًا بالليرة السورية';
      }
    }
    if (kind == InputKind.percent &&
        (!RegExp(r'^\d{1,3}(\.\d{1,2})?$').hasMatch(value) ||
            double.parse(value) > 100)) {
      return 'أدخل نسبة من 0 إلى 100 بمنزلتين على الأكثر';
    }
    if (kind == InputKind.reference && !RegExp(r'^\d+$').hasMatch(value)) {
      return 'أدخل رقم الحوالة';
    }
    if (kind == InputKind.wallet &&
        !RegExp(r'^[A-Za-z0-9-]+$').hasMatch(value)) {
      return 'راجع عنوان المحفظة';
    }
    return null;
  }

  dynamic parse(String raw) => switch (kind) {
    InputKind.percent => (double.parse(clean(raw)) * 100).round(),
    InputKind.amount || InputKind.fee => int.parse(clean(raw)),
    _ => clean(raw),
  };
}

class InlineForm extends StatefulWidget {
  const InlineForm({
    required this.fields,
    required this.submit,
    required this.label,
    required this.busy,
    this.extra,
    this.photoLabel,
    this.photoUrl,
    this.amounts = false,
    super.key,
  });
  final List<Field> fields;
  final Future<void> Function(Json) submit;
  final String label;
  final Widget? extra;
  final String? photoLabel, photoUrl;
  final bool busy, amounts;
  @override
  State<InlineForm> createState() => _InlineFormState();
}

class _InlineFormState extends State<InlineForm>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final form = GlobalKey<FormState>();
  Uint8List? photo;
  bool changed = false, picking = false;

  Future<void> selectPhoto() async {
    if (picking || widget.busy) return;
    setState(() => picking = true);
    await action(context, () async {
      final result = await pickPhoto();
      if (mounted && result != null) {
        setState(() {
          photo = result;
          changed = true;
        });
      }
    });
    if (mounted) setState(() => picking = false);
  }

  Widget photoEditor(String label) {
    final url = changed ? '' : widget.photoUrl ?? '';
    final hasPhoto = photo != null || url.isNotEmpty;
    return Row(
      spacing: 12,
      children: [
        Photo(url, label: label, size: 76, bytes: photo),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: picking || widget.busy ? null : selectPhoto,
                icon: const Icon(Icons.photo_library_outlined, size: 19),
                label: Text(
                  hasPhoto ? 'تغيير $label' : 'إضافة $label',
                  textAlign: TextAlign.center,
                ),
              ),
              if (hasPhoto)
                TextButton(
                  onPressed: picking || widget.busy
                      ? null
                      : () => setState(() {
                          photo = null;
                          changed = true;
                        }),
                  child: const Text('إزالة الصورة'),
                ),
              if (!hasPhoto && changed && (widget.photoUrl ?? '').isNotEmpty)
                TextButton(
                  onPressed: widget.busy
                      ? null
                      : () => setState(() => changed = false),
                  child: const Text('تراجع عن الإزالة'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  late final inputs = {
    for (final f in widget.fields)
      f.key: TextEditingController(text: f.initial),
  };
  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (widget.photoLabel case final String label) photoEditor(label),
          if (widget.amounts)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final value in [5000, 10000, 25000])
                  ActionChip(
                    label: Text(syp(value).split(' ').first),
                    onPressed: widget.busy
                        ? null
                        : () => inputs['amount']!.text = '$value',
                  ),
              ],
            ),
          for (final f in widget.fields)
            TextFormField(
              controller: inputs[f.key],
              enabled: !widget.busy,
              validator: f.validate,
              textInputAction: f == widget.fields.last
                  ? TextInputAction.done
                  : TextInputAction.next,
              keyboardType: f.numeric
                  ? TextInputType.numberWithOptions(
                      decimal: f.kind == InputKind.percent,
                    )
                  : TextInputType.text,
              textDirection: f.numeric || f.kind == InputKind.wallet
                  ? TextDirection.ltr
                  : null,
              decoration: InputDecoration(
                labelText: f.label,
                errorMaxLines: 2,
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(14),
                  child: LineIcon(f.icon, size: 21),
                ),
              ),
            ),
          ?widget.extra,
          FilledButton.icon(
            icon: const LineIcon('check', size: 20),
            label: Text(widget.label),
            onPressed: widget.busy || picking
                ? null
                : () async {
                    if (!form.currentState!.validate()) return;
                    FocusScope.of(context).unfocus();
                    await widget.submit({
                      if (changed)
                        'photoData': photo == null
                            ? null
                            : base64Encode(photo!),
                      for (final f in widget.fields)
                        f.key: f.parse(inputs[f.key]!.text),
                    });
                  },
          ),
        ],
      ),
    );
  }
}
