import 'package:material_ui/material_ui.dart';

import '../core/brand.dart';
import '../core/ui.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({required this.finish, super.key});
  final Future<void> Function() finish;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  static const slides = [
    (
      image: menuPhoto,
      icon: Icons.restaurant_menu_rounded,
      headline: 'شو عبالك اليوم؟',
      description: 'تصفّح الوجبات، اختار اللي بتحبّه، واطلب من جوّالك.',
    ),
    (
      image: deliveryPhoto,
      icon: Icons.delivery_dining_rounded,
      headline: 'من المطبخ لبابك',
      description: 'حدّد موقعك وتابع حالة طلبك. Wassel بيخبرك لما يصير بالطريق.',
    ),
  ];
  final pages = PageController();
  int current = 0;
  bool busy = false;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.finish();
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        message(context, 'تعذر حفظ الإعداد. جرّب مرة ثانية.');
      }
    }
  }

  void next() {
    if (current == slides.length - 1) {
      finish();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(current + 1);
    } else {
      pages.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(gradient: brandGradient),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 18),
          child: Column(
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset('assets/wassel-icon.png', width: 40),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Wassel',
                    style: TextStyle(
                      color: brandCream,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: busy ? null : finish,
                    style: TextButton.styleFrom(foregroundColor: brandCream),
                    child: const Text('تخطي'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: PageView.builder(
                  controller: pages,
                  itemCount: slides.length,
                  onPageChanged: (page) => setState(() => current = page),
                  itemBuilder: (context, index) {
                    final slide = slides[index];
                    final height = MediaQuery.sizeOf(context).height;
                    return ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        SizedBox(
                          height: (height * .43).clamp(180, 440).toDouble(),
                          child: BrandPhoto(
                            asset: slide.image,
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: CircleAvatar(
                                radius: 27,
                                backgroundColor: brandCream,
                                foregroundColor: brandPlum,
                                child: Icon(slide.icon, size: 28),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          slide.headline,
                          style: const TextStyle(
                            color: brandCream,
                            fontSize: 37,
                            height: 1.16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          slide.description,
                          style: TextStyle(
                            color: brandCream.withValues(alpha: .85),
                            fontSize: 17,
                            height: 1.35,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: current == i ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        color: current == i
                            ? gold
                            : gold.withValues(alpha: .38),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 17),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy ? null : next,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(53),
                    backgroundColor: gold,
                    foregroundColor: brandPlum,
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('هيا بنا'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
