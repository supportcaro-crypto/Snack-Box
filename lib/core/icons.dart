import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

// Snack Box line icons, rendered locally with the current theme.
const _icons = {
  'burger': '<path d="M3 10a9 7 0 0 1 18 0zM3 16h18v1a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4zM2 13h8l2 1.5L14 13h8M9 7h.1M14 6h.1"/>',
  'bread': '<path d="M4 11a4.5 4.5 0 0 1 1-8h14a4.5 4.5 0 0 1 1 8v8q0 2-2 2H6q-2 0-2-2zM8 8v3M12 7v4M16 8v3"/>',
  'grill': '<path d="M3 11h18a9 7 0 0 1-18 0ZM9 18l-2 4M15 18l2 4M7 8C5 6 9 5 7 3M12 7C10 5 14 4 12 2M17 8C15 6 19 5 17 3"/>',
  'pizza': '<path d="M3 6a15 15 0 0 1 18 0L12 22zM5 9a12 12 0 0 1 14 0"/><circle cx="10" cy="11" r="1"/><circle cx="13" cy="15" r=".8"/>',

  'menu': '<path d="M5 3v7a2.5 2.5 0 0 0 2.5 2.5V21M10 3v7M5 3v7M18 21V3c-2.2 1-3.5 3.6-3.5 7 0 2 1.2 3 3.5 3"/>',
  'cart': '<circle cx="9" cy="20" r="1.5"/><circle cx="18" cy="20" r="1.5"/><path d="M2 3h3l2.7 12.4a2 2 0 0 0 2 1.6h7.7a2 2 0 0 0 2-1.5L21 8H6"/>',
  'receipt': '<path d="M5 3h14v18l-3-2-2 2-2-2-2 2-2-2-3 2z"/><path d="M9 8h6M9 12h6"/>',
  'list': '<rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 4h6v3H9zM9 12h6M9 16h4"/>',
  'box':
      '<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/><path d="M3 7l9 4 9-4M12 11v10"/>',
  'bike': '<circle cx="6" cy="17" r="3.5"/><circle cx="18" cy="17" r="3.5"/><path d="M6 17l4-8h5l3 8M10 9L8.5 6H6M13 13h-3.5"/>',
  'pin': '<path d="M12 21s7-6.2 7-11a7 7 0 0 0-14 0c0 4.8 7 11 7 11z"/><circle cx="12" cy="10" r="2.5"/>',
  'phone': '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z"/>',
  'user': '<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4.4 3.6-7 8-7s8 2.6 8 7"/>',
  'lock': '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
  'note': '<path d="M5 3h10l4 4v14H5z"/><path d="M9 12h6M9 16h6"/>',
  'plus': '<path d="M12 5v14M5 12h14"/>',
  'minus': '<path d="M5 12h14"/>',
  'check': '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  'clock': '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  'flame': '<path d="M12 3c1 4 5 5 5 10a5 5 0 0 1-10 0c0-2 1-3 2-4 0 2 1 3 2 3 0-3-1-5 1-9z"/>',
  'trash': '<path d="M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6"/>',
  'edit': '<path d="M4 20h4L19 9l-4-4L4 16z"/>',
  'power': '<path d="M12 3v9"/><path d="M6.3 6.8a8 8 0 1 0 11.4 0"/>',
  'search': '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>',
  'bell': '<path d="M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 21h4"/>',
  'trend': '<path d="M3 17l6-6 4 4 8-8M15 7h6v6"/>',
  'copy': '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V5a1 1 0 0 0-1-1H5a1 1 0 0 0-1 1v10a1 1 0 0 0 1 1h3"/>',
  'wallet': '<path d="M3 7h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><path d="M3 7l12-3v3M17 14h2"/>',
  'moon': '<path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5z"/>',
  'sun': '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  'chat': '<path d="M4 5h16v11H9l-5 4z"/>',
  'shop': '<path d="M4 11V21H20V11M3 4H21L23 10Q20 14 17 10Q14 14 12 10Q9 14 6 10Q3 14 1 10ZM9 21V15H15V21"/>',
};

class LineIcon extends StatelessWidget {
  const LineIcon(this.name, {this.color, this.size = 23, super.key});
  final String name;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="black" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">${_icons[name]!}</svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(
      color ??
          IconTheme.of(context).color ??
          Theme.of(context).colorScheme.onSurface,
      BlendMode.srcIn,
    ),
  );
}
