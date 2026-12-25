import 'package:flutter/material.dart';
import '../core/ledger.dart';

const emerald = Color(0xff087c68);
const expenseTone = Color(0xffad4e55);
const teal = Color(0xff174c43);
const mint = Color(0xffddf4ea);
const ice = Color(0xffdcebfa);
const lavender = Color(0xffeae1fa);

/// The visual style is independent of brightness, content and platform.
/// ThemeExtension makes the selection available inside dialogs and nested routes.
class KharchaVisualStyle extends ThemeExtension<KharchaVisualStyle> {
  final bool glass;
  const KharchaVisualStyle({required this.glass});

  @override
  KharchaVisualStyle copyWith({bool? glass}) =>
      KharchaVisualStyle(glass: glass ?? this.glass);

  @override
  KharchaVisualStyle lerp(KharchaVisualStyle? other, double t) =>
      t < .5 || other == null ? this : other;
}

bool usesGlass(BuildContext context) =>
    Theme.of(context).extension<KharchaVisualStyle>()?.glass ?? true;

ThemeData glacier(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(seedColor: emerald, brightness: brightness).copyWith(
        primary: dark ? const Color(0xff79ddc3) : emerald,
        onPrimary: dark ? const Color(0xff092d27) : Colors.white,
        surface: dark ? const Color(0xff193540) : const Color(0xfff3faf8),
        onSurface: dark ? const Color(0xffe5faf4) : teal,
      );
  return ThemeData(
    useMaterial3: true,
    extensions: const [KharchaVisualStyle(glass: true)],
    colorScheme: scheme,
    brightness: brightness,
    scaffoldBackgroundColor: Colors.transparent,
    fontFamily: null,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white10 : Colors.white.withValues(alpha: .85),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: scheme.outline.withValues(alpha: .22)),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    textTheme: TextTheme(
      titleLarge: TextStyle(
        fontSize: 27,
        letterSpacing: -.7,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        letterSpacing: -.2,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: scheme.onSurface,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        color: scheme.onSurface.withValues(alpha: .78),
      ),
    ),
  );
}

/// Android-style Material 3: solid tonal surfaces, native Material component
/// geometry and no Glacier gradients, glass borders or decorative shadows.
ThemeData androidMaterial(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: emerald,
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: const [KharchaVisualStyle(glass: false)],
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.secondaryContainer,
      elevation: 0,
      height: 72,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outline),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      showDragHandle: true,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class GlacierBackground extends StatelessWidget {
  final Widget child;
  const GlacierBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!usesGlass(context)) {
      return ColoredBox(color: theme.colorScheme.surface, child: child);
    }
    final dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [
                  const Color(0xff0c2526),
                  const Color(0xff173947),
                  const Color(0xff242945),
                ]
              : [
                  const Color(0xffe3f5ed),
                  const Color(0xffd2e8f5),
                  const Color(0xffe8e3f5),
                ],
          stops: const [0, .48, 1],
        ),
      ),
      child: child,
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final bool hero;
  final EdgeInsetsGeometry padding;
  const GlassCard({
    super.key,
    required this.child,
    this.hero = false,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!usesGlass(context)) {
      return SizedBox(
        width: double.infinity,
        child: Card.filled(
          margin: const EdgeInsets.only(bottom: 12),
          color: hero
              ? const Color(0xff14574f)
              : theme.colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: hero
                ? BorderSide.none
                : BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: padding,
            child: hero
                ? DefaultTextStyle.merge(
                    style: const TextStyle(color: Colors.white),
                    child: child,
                  )
                : child,
          ),
        ),
      );
    }
    final dark = theme.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: padding,
      decoration: BoxDecoration(
        gradient: hero
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xff14574f),
                  Color(0xff247c70),
                  Color(0xff438d81),
                ],
              )
            : null,
        color: hero
            ? null
            : (dark
                  ? const Color(0xff234552).withValues(alpha: .75)
                  : Colors.white.withValues(alpha: .77)),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? .13 : .73),
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xff476e86).withValues(alpha: .11),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: hero
          ? CustomPaint(
              painter: const _GlacierArcs(),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: child,
              ),
            )
          : child,
    );
  }
}

Widget heading(BuildContext c, String title, String subtitle) => Padding(
  padding: const EdgeInsets.only(bottom: 16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(c).textTheme.titleLarge),
      const SizedBox(height: 4),
      Text(subtitle, style: Theme.of(c).textTheme.bodySmall),
    ],
  ),
);
Widget big(String value, {Color? color}) => Text(
  value,
  style: TextStyle(
    fontWeight: FontWeight.w800,
    fontSize: 29,
    color: color,
    letterSpacing: -.8,
  ),
  maxLines: 2,
);
Widget section(BuildContext c, String title, {Widget? action}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 9),
  child: Row(
    children: [
      Expanded(child: Text(title, style: Theme.of(c).textTheme.titleMedium)),
      if (action != null) action,
    ],
  ),
);
String fmt(Ledger l, int minor, String? currency) =>
    money(minor, currency ?? l.currency, hide: l.hide);
IconData glyph(String key) => switch (key) {
  'Cash' => Icons.payments_outlined,
  'Bank account' => Icons.account_balance_outlined,
  'Savings account' => Icons.savings_outlined,
  'Digital wallet' => Icons.account_balance_wallet_outlined,
  'food' => Icons.restaurant,
  'transport' => Icons.directions_car_outlined,
  'home' => Icons.home_outlined,
  'shopping' => Icons.shopping_bag_outlined,
  'health' => Icons.favorite_border,
  'education' => Icons.school_outlined,
  'travel' => Icons.flight,
  'goal' => Icons.flag_outlined,
  'car' => Icons.directions_car_outlined,
  'house' => Icons.house_outlined,
  'gift' => Icons.card_giftcard_outlined,
  'emergency' => Icons.shield_outlined,
  'bill' => Icons.receipt_long_outlined,
  'income' => Icons.south_west,
  'expense' => Icons.north_east,
  'transfer' => Icons.swap_horiz,
  'tag' => Icons.sell_outlined,
  _ => Icons.account_balance_wallet_outlined,
};
Widget tileIcon(String key, {Color? color}) => Container(
  width: 46,
  height: 46,
  decoration: BoxDecoration(
    color: (color ?? emerald).withValues(alpha: .12),
    borderRadius: BorderRadius.circular(12),
  ),
  child: Icon(glyph(key), size: 21, color: color ?? emerald),
);

class EmptyCard extends StatelessWidget {
  final String title, subtitle;
  final String? action;
  final VoidCallback? onAction;
  const EmptyCard(
    this.title,
    this.subtitle, {
    super.key,
    this.action,
    this.onAction,
  });
  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      children: [
        const Icon(Icons.inbox_outlined, size: 38),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 5),
        Text(subtitle, textAlign: TextAlign.center),
        if (action != null) ...[
          const SizedBox(height: 14),
          FilledButton(onPressed: onAction, child: Text(action!)),
        ],
      ],
    ),
  );
}

class _GlacierArcs extends CustomPainter {
  const _GlacierArcs();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
    );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..color = Colors.white.withValues(alpha: .055);
    final center = Offset(size.width + 18, size.height * .24);
    for (double r = size.height * .56; r < size.height * 2; r += 27) {
      canvas.drawCircle(center, r, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
