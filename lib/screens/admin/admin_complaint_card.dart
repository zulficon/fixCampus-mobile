import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/models.dart';
import '../../services/admin_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/responsive_layout.dart';
import '../../widgets/status_badge.dart';

/// Yönetici panelinde tek bir ilan şikâyetini ve inceleme aksiyonlarını gösterir.
class AdminComplaintCard extends StatelessWidget {
  const AdminComplaintCard({
    super.key,
    required this.complaint,
    required this.isBusy,
    required this.onDismissComplaint,
    required this.onHideListing,
  });

  final AdminComplaint complaint;
  final bool isBusy;
  final VoidCallback? onDismissComplaint;
  final VoidCallback? onHideListing;

  static const _danger = Color(0xFFDC2626);
  static const _warningBg = Color(0xFFFFF7ED);
  static const _warningBorder = Color(0xFFFED7AA);
  static const _warningFg = Color(0xFF9A3412);

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat(
      'dd.MM.yyyy, HH:mm',
    ).format(complaint.olusturulmaTarihi.toLocal());
    final isPending = complaint.durum == SikayetDurumu.bekliyor;
    final isHidden = complaint.ilanDurum == IlanDurumu.gizli;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.cardInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge.tur(tur: complaint.ilanTur),
                StatusBadge.durum(durum: complaint.ilanDurum),
                StatusBadge.custom(
                  customLabel: isPending ? 'Bekliyor' : 'İncelendi',
                  customBg: isPending ? _warningBg : AppTheme.foundTint,
                  customTextColor: isPending ? _warningFg : AppTheme.foundDark,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              complaint.ilanBaslik,
              style: AppTheme.cardTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isPending ? _warningBg : AppTheme.bg,
                borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                border: Border.all(
                  color: isPending ? _warningBorder : AppTheme.line,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.flag_outlined,
                        size: 15,
                        color: isPending ? _warningFg : AppTheme.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Şikâyet nedeni',
                          style: AppTheme.label.copyWith(
                            fontSize: 11.5,
                            color: isPending ? _warningFg : AppTheme.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    complaint.neden,
                    style: AppTheme.body.copyWith(color: AppTheme.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _MetadataRow(
              icon: Icons.person_outline,
              label: 'İlan sahibi',
              value: complaint.ilanSahibi,
            ),
            const SizedBox(height: 4),
            _MetadataRow(
              icon: Icons.report_gmailerrorred_outlined,
              label: 'Bildiren',
              value: complaint.bildirenAdSoyad,
            ),
            const SizedBox(height: 4),
            _MetadataRow(
              icon: Icons.schedule_outlined,
              label: 'Tarih',
              value: formattedDate,
            ),
            const Divider(height: 22, color: AppTheme.line),
            if (isPending) ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final stackActions =
                      constraints.maxWidth < 310 ||
                      ResponsiveLayout.of(context).isLargeText;
                  final closeButton = OutlinedButton.icon(
                    key: ValueKey('admin_close_complaint_${complaint.id}'),
                    onPressed: isBusy ? null : onDismissComplaint,
                    style: AppTheme.buttonStyle(
                      outlined: true,
                      horizontalPadding: 10,
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 17),
                    label: const Text(
                      'İncelemeyi kapat',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                  final hideButton = ElevatedButton.icon(
                    key: ValueKey('admin_hide_listing_${complaint.id}'),
                    onPressed: isBusy ? null : onHideListing,
                    style: AppTheme.buttonStyle(
                      backgroundColor: _danger,
                      foregroundColor: AppTheme.surface,
                      horizontalPadding: 10,
                    ),
                    icon: const Icon(Icons.visibility_off_outlined, size: 17),
                    label: const Text(
                      'İlanı gizle',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                  if (stackActions) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        closeButton,
                        const SizedBox(height: 8),
                        hideButton,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: closeButton),
                      const SizedBox(width: 10),
                      Expanded(child: hideButton),
                    ],
                  );
                },
              ),
              if (isBusy) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(
                  semanticsLabel: 'Şikâyet işlemi yapılıyor',
                ),
              ],
            ] else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isHidden ? AppTheme.inactiveBg : AppTheme.foundTint,
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
                child: Row(
                  children: [
                    Icon(
                      isHidden
                          ? Icons.visibility_off_outlined
                          : Icons.verified_outlined,
                      size: 16,
                      color: isHidden
                          ? AppTheme.inactiveText
                          : AppTheme.foundDark,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isHidden
                            ? 'İlan gizlendi · İnceleme tamamlandı'
                            : 'İlan yayında bırakıldı · İnceleme tamamlandı',
                        style: AppTheme.meta.copyWith(
                          fontSize: 12.5,
                          color: isHidden
                              ? AppTheme.inactiveText
                              : AppTheme.foundDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: AppTheme.muted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Wrap(
            spacing: 4,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('$label:', style: AppTheme.meta.copyWith(fontSize: 12.5)),
              Text(
                value,
                style: AppTheme.bodyStrong.copyWith(
                  fontSize: 12.5,
                  color: AppTheme.inkSoft,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
