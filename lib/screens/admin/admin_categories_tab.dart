import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/responsive_layout.dart';
import '../../widgets/status_badge.dart';
import 'admin_category_dialog.dart';

/// Yönetici paneli Kategoriler sekmesi (tür filtresi ve kategori ekleme/düzenleme/silme).
class AdminCategoriesTab extends StatelessWidget {
  const AdminCategoriesTab({
    super.key,
    required this.hasService,
    required this.categories,
    required this.selectedType,
    required this.isLoading,
    required this.error,
    required this.busyCategoryId,
    required this.onTypeChanged,
    required this.onRefresh,
    required this.onCreateCategory,
    required this.onEditCategory,
    required this.onDeleteCategory,
  });

  final bool hasService;
  final List<Kategori> categories;
  final IlanTuru? selectedType;
  final bool isLoading;
  final String? error;
  final String? busyCategoryId;
  final ValueChanged<IlanTuru?> onTypeChanged;
  final Future<void> Function() onRefresh;
  final VoidCallback onCreateCategory;
  final ValueChanged<Kategori> onEditCategory;
  final ValueChanged<Kategori> onDeleteCategory;

  static const _danger = Color(0xFFDC2626);

  @override
  Widget build(BuildContext context) {
    final filtered = selectedType == null
        ? categories
        : categories.where((c) => c.tur == selectedType).toList();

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
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked =
                        constraints.maxWidth < 310 ||
                        ResponsiveLayout.of(context).isLargeText;
                    final titleColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kampüs Kategorileri',
                          style: AppTheme.bodyStrong.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          selectedType == null
                              ? '${categories.length} kategori tanımlı'
                              : '${filtered.length} ${listingTypeLabel(selectedType!).toLowerCase()} kategorisi',
                          style: AppTheme.meta.copyWith(fontSize: 12),
                        ),
                      ],
                    );
                    final addButton = ElevatedButton.icon(
                      key: const ValueKey('admin_add_category_button'),
                      onPressed: hasService ? onCreateCategory : null,
                      style: AppTheme.buttonStyle(
                        backgroundColor: AppTheme.ink,
                        foregroundColor: AppTheme.surface,
                        horizontalPadding: 14,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Yeni Kategori'),
                    );
                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          titleColumn,
                          const SizedBox(height: 8),
                          addButton,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: titleColumn),
                        const SizedBox(width: 8),
                        addButton,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _CategoryFilterChip(
                        chipKey: const ValueKey('admin_cat_filter_all'),
                        label: 'Tümü',
                        selected: selectedType == null,
                        onTap: () => onTypeChanged(null),
                      ),
                      for (final type in IlanTuru.values) ...[
                        const SizedBox(width: 8),
                        _CategoryFilterChip(
                          chipKey: ValueKey('admin_cat_filter_${type.apiValue}'),
                          label: listingTypeLabel(type),
                          selected: selectedType == type,
                          onTap: () => onTypeChanged(type),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (error != null && categories.isNotEmpty)
          Material(
            color: const Color(0xFFFEF2F2),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, size: 18, color: _danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      error!,
                      style: AppTheme.body.copyWith(
                        fontSize: 12.5,
                        color: _danger,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onRefresh,
                    child: const Text('Yenile'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: ResponsiveContent(
            maxWidth: 720,
            child: _buildBody(filtered),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(List<Kategori> filtered) {
    if (isLoading && categories.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('Kategoriler yükleniyor…', style: AppTheme.meta),
          ],
        ),
      );
    }

    if (error != null && categories.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.error_outline,
            title: 'Kategoriler Yüklenemedi',
            description: error!,
            actionLabel: 'Tekrar dene',
            onAction: onRefresh,
          ),
        ),
      );
    }

    if (filtered.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyState(
              icon: Icons.category_outlined,
              title: selectedType == null
                  ? 'Henüz Kategori Yok'
                  : 'Bu Türde Kategori Yok',
              description: selectedType == null
                  ? 'İlan oluşturma formunda kullanılacak yeni bir kategori ekleyebilirsiniz.'
                  : '${listingTypeLabel(selectedType!)} ilanları için tanımlı kategori bulunmuyor.',
              actionLabel: hasService ? 'Yeni Kategori Ekle' : null,
              onAction: hasService ? onCreateCategory : null,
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
        itemCount: filtered.length + (isLoading ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (isLoading && index == 0) {
            return const LinearProgressIndicator(
              semanticsLabel: 'Kategori listesi yenileniyor',
            );
          }
          final category = filtered[isLoading ? index - 1 : index];
          final busy = busyCategoryId == category.id;
          return _CategoryItemCard(
            category: category,
            hasService: hasService,
            isBusy: busy,
            onEdit: () => onEditCategory(category),
            onDelete: () => onDeleteCategory(category),
          );
        },
      ),
    );
  }
}

class _CategoryItemCard extends StatelessWidget {
  const _CategoryItemCard({
    required this.category,
    required this.hasService,
    required this.isBusy,
    required this.onEdit,
    required this.onDelete,
  });

  final Kategori category;
  final bool hasService;
  final bool isBusy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (category.tur) {
      IlanTuru.sosyal => (
        AppTheme.primaryTint,
        AppTheme.primaryDark,
        Icons.groups_outlined,
      ),
      IlanTuru.kayip => (
        AppTheme.lostTint,
        AppTheme.lostDark,
        Icons.search_outlined,
      ),
      IlanTuru.buluntu => (
        AppTheme.foundTint,
        AppTheme.foundDark,
        Icons.inventory_2_outlined,
      ),
    };

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppTheme.iconRadius),
              ),
              child: Icon(icon, color: fg, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.ad,
                    style: AppTheme.bodyStrong.copyWith(fontSize: 14.5),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  StatusBadge.tur(tur: category.tur),
                ],
              ),
            ),
            if (isBusy)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else ...[
              IconButton(
                key: ValueKey('admin_edit_category_${category.id}'),
                tooltip: 'Kategoriyi düzenle',
                icon: const Icon(Icons.edit_outlined, size: 20),
                color: AppTheme.inkSoft,
                onPressed: hasService ? onEdit : null,
              ),
              IconButton(
                key: ValueKey('admin_delete_category_${category.id}'),
                tooltip: 'Kategoriyi sil',
                icon: const Icon(Icons.delete_outline, size: 20),
                color: hasService
                    ? const Color(0xFFDC2626)
                    : AppTheme.placeholder,
                onPressed: hasService ? onDelete : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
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
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Text(
              label,
              style: AppTheme.bodyStrong.copyWith(
                fontSize: 12.5,
                color: selected ? AppTheme.primaryDark : AppTheme.inkSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
