import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

/// Kayıp ve buluntu ilanları için "Kaybettim" / "Buldum" etiket seçicisi.
class LostFoundTagSelector extends StatelessWidget {
  const LostFoundTagSelector({
    super.key,
    required this.selectedTur,
    required this.onSelected,
    this.enabled = true,
  });

  final IlanTuru selectedTur;
  final ValueChanged<IlanTuru> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isLost = selectedTur == IlanTuru.kayip;
    final isFound = selectedTur == IlanTuru.buluntu;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.smallCardRadius),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _TagOptionButton(
                  buttonKey: const ValueKey('lost_found_tag_kayip'),
                  label: 'Kaybettim',
                  icon: Icons.search_outlined,
                  selected: isLost,
                  enabled: enabled,
                  activeBg: AppTheme.lostTint,
                  activeBorder: AppTheme.lost,
                  activeFg: AppTheme.lostDark,
                  onTap: () => onSelected(IlanTuru.kayip),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TagOptionButton(
                  buttonKey: const ValueKey('lost_found_tag_buluntu'),
                  label: 'Buldum',
                  icon: Icons.inventory_2_outlined,
                  selected: isFound,
                  enabled: enabled,
                  activeBg: AppTheme.foundTint,
                  activeBorder: AppTheme.found,
                  activeFg: AppTheme.foundDark,
                  onTap: () => onSelected(IlanTuru.buluntu),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isLost
                ? 'Kaybettiğiniz eşyanın ayırt edici özelliklerini ve son görüldüğü yeri yazın.'
                : 'Bulduğunuz eşyayı ve teslim ettiğiniz veya bırakacağınız noktayı belirtin.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.meta.copyWith(fontSize: 11.5, height: 1.2),
          ),
        ],
      ),
    );
  }
}

/// Düzenleme modunda kayıp/buluntu ilanının "Aktif" veya "Çözüldü" durumunu seçtirir.
class LostFoundStatusSelector extends StatelessWidget {
  const LostFoundStatusSelector({
    super.key,
    required this.value,
    required this.tur,
    required this.onChanged,
    this.enabled = true,
  });

  final IlanDurumu value;
  final IlanTuru tur;
  final ValueChanged<IlanDurumu> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isResolved = value == IlanDurumu.cozuldu;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.smallCardRadius),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.task_alt_outlined,
                size: 17,
                color: AppTheme.ink,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'İlan Durumu',
                  style: AppTheme.bodyStrong.copyWith(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _TagOptionButton(
                  buttonKey: const ValueKey('lost_found_status_aktif'),
                  label: 'Aktif',
                  icon: Icons.pending_actions_outlined,
                  selected: !isResolved,
                  enabled: enabled,
                  activeBg: AppTheme.primaryTint,
                  activeBorder: AppTheme.primary,
                  activeFg: AppTheme.primaryDark,
                  onTap: () => onChanged(IlanDurumu.aktif),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TagOptionButton(
                  buttonKey: const ValueKey('lost_found_status_cozuldu'),
                  label: 'Çözüldü',
                  icon: Icons.check_circle_outline,
                  selected: isResolved,
                  enabled: enabled,
                  activeBg: AppTheme.foundTint,
                  activeBorder: AppTheme.found,
                  activeFg: AppTheme.foundDark,
                  onTap: () => onChanged(IlanDurumu.cozuldu),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: isResolved ? AppTheme.foundTint : AppTheme.bg,
              borderRadius: BorderRadius.circular(AppTheme.controlRadius),
              border: Border.all(
                color: isResolved
                    ? AppTheme.found.withValues(alpha: 0.35)
                    : AppTheme.line,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isResolved ? Icons.verified_outlined : Icons.info_outline,
                  size: 16,
                  color: isResolved ? AppTheme.foundDark : AppTheme.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isResolved
                        ? (tur == IlanTuru.kayip
                              ? 'Kayıp eşya bulundu olarak işaretlenecek.'
                              : 'Bulunan eşya sahibine teslim edildi (Çözüldü).')
                        : 'İlan akışta açık/aktif olarak görünmeye devam eder.',
                    style: AppTheme.meta.copyWith(
                      fontSize: 12,
                      color: isResolved ? AppTheme.foundDark : AppTheme.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TagOptionButton extends StatelessWidget {
  const _TagOptionButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.activeBg,
    required this.activeBorder,
    required this.activeFg,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final Color activeBg;
  final Color activeBorder;
  final Color activeFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? activeBg : AppTheme.bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          side: BorderSide(
            color: selected ? activeBorder : AppTheme.lineStrong,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? activeFg : AppTheme.muted,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyStrong.copyWith(
                      fontSize: 13,
                      color: selected ? activeFg : AppTheme.inkSoft,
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
}
