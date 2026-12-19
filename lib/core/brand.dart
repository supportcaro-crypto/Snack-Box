import 'package:material_ui/material_ui.dart';

const gold = Color(0xfff9c571);
const brandPlum = Color(0xff290d1c);
const brandRose = Color(0xff672342);
const brandCream = Color(0xfffff3df);
const menuPhoto = 'assets/brand/menu.webp';
const deliveryPhoto = 'assets/brand/delivery.webp';
const brandGradient = LinearGradient(
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
  colors: [brandRose, brandPlum],
);

class DeliveryMotion extends StatefulWidget {
  const DeliveryMotion({this.color = gold, super.key});
  final Color color;

  @override
  State<DeliveryMotion> createState() => _DeliveryMotionState();
}

class _DeliveryMotionState extends State<DeliveryMotion>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      animation.value = .5;
    } else if (!animation.isAnimating) {
      animation.repeat();
    }
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'جارٍ التحميل',
    child: ExcludeSemantics(
      child: SizedBox(
        width: 176,
        height: 74,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 8,
                left: 14,
                right: 14,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        widget.color.withValues(alpha: 0),
                        widget.color.withValues(alpha: .55),
                        widget.color.withValues(alpha: 0),
                      ],
                    ),
                  ),
                  child: const SizedBox(height: 2),
                ),
              ),
              Transform.translate(
                offset: Offset(
                  -46 + 92 * Curves.easeInOut.transform(animation.value),
                  0,
                ),
                child: Opacity(
                  opacity: (1 - (2 * animation.value - 1).abs() * .75),
                  child: Icon(
                    Icons.delivery_dining,
                    size: 55,
                    color: widget.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class BrandPhoto extends StatelessWidget {
  const BrandPhoto({
    required this.asset,
    required this.child,
    this.alignment = Alignment.bottomRight,
    super.key,
  });
  final String asset;
  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(asset, fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xe8290d1c)],
            ),
          ),
        ),
        Align(alignment: alignment, child: child),
      ],
    ),
  );
}
