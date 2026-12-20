import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/wassel_data.dart';

Future<Uint8List?> pickPhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    imageQuality: 78,
    maxWidth: 1000,
    maxHeight: 1000,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > 2000000) {
    throw const WasselException('اختر صورة أصغر من 2 ميغابايت');
  }
  return bytes;
}

class Photo extends StatelessWidget {
  const Photo(
    this.url, {
    required this.label,
    this.size = 60,
    this.bytes,
    this.placeholder,
    super.key,
  });
  final String url, label;
  final Uint8List? bytes;
  final double size;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final fallback =
        placeholder ??
        ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: const Center(
            child: Icon(Icons.add_photo_alternate_outlined, size: 28),
          ),
        );
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox.square(
        dimension: size,
        child: bytes != null
            ? Image.memory(
                bytes!,
                fit: BoxFit.cover,
                cacheWidth: pixels,
                semanticLabel: label,
                errorBuilder: (_, _, _) => fallback,
              )
            : url.isEmpty
            ? fallback
            : Image.network(
                url,
                fit: BoxFit.cover,
                semanticLabel: label,
                cacheWidth: pixels,
                frameBuilder: (_, child, frame, _) =>
                    frame == null ? fallback : child,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
