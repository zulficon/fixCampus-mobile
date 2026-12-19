import 'package:flutter/material.dart';

/// Farklı Android ekran boyutları için standart genişlik sınıfları.
enum ScreenSizeClass {
  /// Dar telefon ekranları ve bölünmüş ekranlar (`< 360 dp`).
  compact,

  /// Standart Android telefon portre ekranları (`360–599 dp`).
  medium,

  /// Yatay telefon, katlanabilir cihaz ve tablet ekranları (`>= 600 dp`).
  expanded,
}

/// Ekran boyutu, yönelim ve erişilebilirlik yazı tipi ölçeğine göre düzen bilgisi üretir.
class ResponsiveLayout {
  const ResponsiveLayout({
    required this.size,
    required this.textScale,
  });

  factory ResponsiveLayout.of(BuildContext context) {
    final media = MediaQuery.of(context);
    final scaled = media.textScaler.scale(14) / 14;
    return ResponsiveLayout(size: media.size, textScale: scaled);
  }

  final Size size;
  final double textScale;

  ScreenSizeClass get sizeClass {
    if (size.width < 360) return ScreenSizeClass.compact;
    if (size.width >= 600) return ScreenSizeClass.expanded;
    return ScreenSizeClass.medium;
  }

  bool get isCompact => sizeClass == ScreenSizeClass.compact;
  bool get isExpanded => sizeClass == ScreenSizeClass.expanded;
  bool get isLandscape => size.width > size.height;

  /// Kısa yatay telefon ekranları (ör. 640×360, 844×390).
  bool get isShortLandscape => isLandscape && size.height < 480;

  /// Erişilebilirlik yazı tipi büyütülmüş mü (`>= 1.25×`).
  bool get isLargeText => textScale >= 1.25;

  /// Yan yana iki alanın veya iki düğmenin alt alta dizilmesi gereken durumlar.
  bool get shouldStack => isCompact || isLargeText;

  double get horizontalPadding => switch (sizeClass) {
    ScreenSizeClass.compact => 12,
    ScreenSizeClass.medium => 16,
    ScreenSizeClass.expanded => 24,
  };
}

/// Geniş yatay ekranlarda ve tabletlerde içeriği okunabilir maksimum genişlikte ortalar.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = 680,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    Widget content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    );
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }
    return Align(
      alignment: Alignment.topCenter,
      child: content,
    );
  }
}
