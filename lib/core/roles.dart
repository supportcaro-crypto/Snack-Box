import 'package:material_ui/material_ui.dart';

import 'icons.dart';

const roles = {
  'customer': 'زبون',
  'restaurant': 'متجر',
  'driver': 'مندوب توصيل',
  'admin': 'الإدارة',
};
const roleIcon = {
  'customer': 'cart',
  'restaurant': 'shop',
  'driver': 'bike',
  'admin': 'list',
};

class RoleOptions extends StatelessWidget {
  const RoleOptions(
    this.selected,
    this.choose, {
    this.includeCustomer = false,
    super.key,
  });
  final String selected;
  final ValueChanged<String>? choose;
  final bool includeCustomer;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 9,
    runSpacing: 8,
    children: [
      for (final key in [
        if (includeCustomer) 'customer',
        'restaurant',
        'driver',
      ])
        ChoiceChip(
          avatar: LineIcon(
            roleIcon[key]!,
            size: 19,
            color: selected == key
                ? const Color(0xff14213d)
                : Theme.of(context).colorScheme.onSurface,
          ),
          label: Text(roles[key]!),
          selected: selected == key,
          showCheckmark: false,
          onSelected: choose == null ? null : (_) => choose!(key),
        ),
    ],
  );
}
