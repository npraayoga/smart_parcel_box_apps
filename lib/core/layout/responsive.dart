import 'package:flutter/material.dart';

/// Titik pemisah lebar layar (Material window size classes).
class Breakpoints {
  const Breakpoints._();

  /// < 600: ponsel potret → bar navigasi bawah.
  static const double compact = 600;

  /// ≥ 840: tata letak dua kolom di beranda.
  static const double twoColumn = 840;

  /// ≥ 1000: rail navigasi diperluas dengan label.
  static const double expanded = 1000;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compact;
}

/// Memusatkan isi dengan lebar maksimum agar nyaman di tablet/lanskap,
/// dan memberi jarak tepi yang menyesuaikan lebar layar.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    super.key,
    required this.child,
    this.maxWidth = 720,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Jarak tepi horizontal: lebih lega di layar lebar.
double pagePadding(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= Breakpoints.compact ? 24 : 16;

/// Daftar bergulir terpusat dengan jarak antar-item. Dipakai semua layar daftar.
class PageList extends StatelessWidget {
  const PageList({
    super.key,
    required this.children,
    this.maxWidth = 720,
  });

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final pad = pagePadding(context);
    return ContentWidth(
      maxWidth: maxWidth,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(pad, 8, pad, 24),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}
