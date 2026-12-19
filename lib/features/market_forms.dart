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
    this.amounts = false,
    super.key,
  });
  final List<Field> fields;
  final Future<void> Function(Json) submit;
  final String label;
  final Widget? extra;
  final bool busy, amounts;
  @override
  State<InlineForm> createState() => _InlineFormState();
}

class _InlineFormState extends State<InlineForm>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final form = GlobalKey<FormState>();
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
            onPressed: widget.busy
                ? null
                : () async {
                    if (!form.currentState!.validate()) return;
                    FocusScope.of(context).unfocus();
                    await widget.submit({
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
