import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_button.dart';
import 'responsive_layout.dart';
import 'sticker_slot.dart';

/// Boş Veri Durumu Bileşeni (kısa yatay ekranlarda ve büyük yazı tipinde taşma yapmaz)
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.sticker,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final StickerSlot? sticker;

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveLayout.of(context);
    final compactHeight = layout.isShortLandscape;
    final horizontalPad = layout.isCompact ? 20.0 : 32.0;
    final verticalPad = compactHeight ? 20.0 : 40.0;
    final iconPad = compactHeight ? 14.0 : 20.0;
    final iconSize = compactHeight ? 36.0 : 48.0;

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: verticalPad,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              sticker ??
                  Container(
                    padding: EdgeInsets.all(iconPad),
                    decoration: const BoxDecoration(
                      color: AppTheme.primaryTint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: iconSize,
                      color: AppTheme.primaryDark,
                    ),
                  ),
              SizedBox(height: compactHeight ? 12 : 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTheme.cardTitle,
              ),
              const SizedBox(height: 8),
              Text(
                description,
                textAlign: TextAlign.center,
                style: AppTheme.body.copyWith(color: AppTheme.muted),
              ),
              if (actionLabel != null && onAction != null) ...[
                SizedBox(height: compactHeight ? 14 : 20),
                AppButton(
                  onPressed: onAction,
                  label: actionLabel!,
                  fullWidth: false,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
