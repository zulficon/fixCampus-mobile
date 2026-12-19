import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/admin_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/responsive_layout.dart';
import 'admin_complaint_card.dart';

/// Yönetici paneli Şikâyetler sekmesi (durum filtresi, listeleme ve inceleme akışı).
class AdminComplaintsTab extends StatelessWidget {
  const AdminComplaintsTab({
    super.key,
    required this.hasService,
    required this.selectedStatus,
    required this.complaints,
    required this.isLoading,
    required this.error,
    required this.busyComplaintId,
    required this.onStatusChanged,
    required this.onRefresh,
    required this.onDismissComplaint,
    required this.onHideListing,
  });

  final bool hasService;
  final SikayetDurumu selectedStatus;
  final List<AdminComplaint> complaints;
  final bool isLoading;
  final String? error;
  final String? busyComplaintId;
  final ValueChanged<SikayetDurumu> onStatusChanged;
  final Future<void> Function() onRefresh;
  final ValueChanged<AdminComplaint> onDismissComplaint;
  final ValueChanged<AdminComplaint> onHideListing;

  @override
  Widget build(BuildContext context) {
    final isPendingFilter = selectedStatus == SikayetDurumu.bekliyor;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(bottom: BorderSide(color: AppTheme.line)),
          ),
          child: ResponsiveContent(
            maxWidth: 720,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _StatusFilterChip(
                        chipKey: const ValueKey('admin_filter_bekliyor'),
                        label: 'Bekliyor',
                        icon: Icons.pending_actions_outlined,
                        selected: isPendingFilter,
                        onTap: () => onStatusChanged(SikayetDurumu.bekliyor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatusFilterChip(
                        chipKey: const ValueKey('admin_filter_incelendi'),
                        label: 'İncelendi',
                        icon: Icons.task_alt_outlined,
                        selected: !isPendingFilter,
                        onTap: () => onStatusChanged(SikayetDurumu.incelendi),
                      ),
                    ),
                  ],
                ),
                if (hasService && !isLoading && error == null) ...[
                  const SizedBox(height: 8),
                  Text(
                    isPendingFilter
                        ? '${complaints.length} bekleyen şikâyet'
                        : '${complaints.length} incelenen şikâyet',
                    style: AppTheme.meta.copyWith(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: ResponsiveContent(
            maxWidth: 720,
            child: _buildBody(isPendingFilter),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(bool isPendingFilter) {
    if (!hasService) {
      return const Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Yönetim Servisi Hazır Değil',
            description:
                'Şikâyet inceleme işlemleri için ortak Web API bağlantısı gereklidir.',
          ),
        ),
      );
    }

    if (isLoading && complaints.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('Şikâyetler yükleniyor…', style: AppTheme.meta),
          ],
        ),
      );
    }

    if (error != null && complaints.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.error_outline,
            title: 'Şikâyetler Yüklenemedi',
            description: error!,
            actionLabel: 'Tekrar dene',
            onAction: onRefresh,
          ),
        ),
      );
    }

    if (complaints.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyState(
              icon: isPendingFilter
                  ? Icons.verified_user_outlined
                  : Icons.history_outlined,
              title: isPendingFilter
                  ? 'Bekleyen Şikâyet Yok'
                  : 'İncelenen Şikâyet Yok',
              description: isPendingFilter
                  ? 'Şu anda inceleme bekleyen bir ilan şikâyeti bulunmuyor.'
                  : 'Henüz incelemesi tamamlanmış bir şikâyet kaydı yok.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: complaints.length + (isLoading ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (isLoading && index == 0) {
            return const LinearProgressIndicator(
              semanticsLabel: 'Şikâyet listesi yenileniyor',
            );
          }
          final complaint = complaints[isLoading ? index - 1 : index];
          final busy = busyComplaintId == complaint.id;
          return AdminComplaintCard(
            complaint: complaint,
            isBusy: busy,
            onDismissComplaint: () => onDismissComplaint(complaint),
            onHideListing: () => onHideListing(complaint),
          );
        },
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.chipKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppTheme.primaryTint : AppTheme.bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          side: BorderSide(
            color: selected ? AppTheme.primary : AppTheme.lineStrong,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: chipKey,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? AppTheme.primaryDark : AppTheme.muted,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyStrong.copyWith(
                      fontSize: 13,
                      color: selected ? AppTheme.primaryDark : AppTheme.inkSoft,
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
