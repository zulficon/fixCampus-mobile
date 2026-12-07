import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_service.dart';
import '../../services/api_exception.dart';
import '../../theme/app_theme.dart';

const minCategoryNameLength = 2;
const maxCategoryNameLength = 60;

/// Kategori adının boşluklardan arındırılmış uzunluğunu doğrular.
String? validateCategoryName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Kategori adını yazın.';
  if (name.length < minCategoryNameLength) {
    return 'Kategori adı en az $minCategoryNameLength karakter olmalıdır.';
  }
  if (name.length > maxCategoryNameLength) {
    return 'Kategori adı en fazla $maxCategoryNameLength karakter olabilir.';
  }
  return null;
}

String listingTypeLabel(IlanTuru type) => switch (type) {
  IlanTuru.sosyal => 'Sosyal',
  IlanTuru.kayip => 'Kayıp',
  IlanTuru.buluntu => 'Buluntu',
};

/// Yönetici panelinde yeni kategori eklemek veya mevcut kategoriyi düzenlemek için form diyalogu.
class AdminCategoryDialog extends StatefulWidget {
  const AdminCategoryDialog({
    super.key,
    required this.service,
    required this.adminUserId,
    this.initialCategory,
  });

  final AdminService service;
  final String adminUserId;
  final Kategori? initialCategory;

  @override
  State<AdminCategoryDialog> createState() => _AdminCategoryDialogState();
}

class _AdminCategoryDialogState extends State<AdminCategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late IlanTuru _selectedType;
  bool _saving = false;
  String? _error;

  bool get _isEditMode => widget.initialCategory != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialCategory?.ad ?? '',
    );
    _selectedType = widget.initialCategory?.tur ?? IlanTuru.sosyal;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool _sameAdmin(AuthProvider auth) =>
      auth.isLoggedIn &&
      !auth.hasSessionError &&
      auth.isAdmin &&
      auth.currentUser?.id == widget.adminUserId;

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    if (_saving || auth.isLoading || !_sameAdmin(auth)) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    final trimmedName = _nameController.text.trim();
    try {
      final saved = _isEditMode
          ? await widget.service.updateCategory(
              widget.initialCategory!.id,
              trimmedName,
              _selectedType,
            )
          : await widget.service.createCategory(trimmedName, _selectedType);
      if (mounted && _sameAdmin(auth)) {
        Navigator.of(context).pop(saved);
      }
    } catch (error) {
      if (mounted && _sameAdmin(auth)) {
        setState(() {
          _error = error is ApiException
              ? error.message
              : 'Kategori kaydedilemedi. Tekrar deneyin.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final sameAdmin = _sameAdmin(auth);
    final allowed = sameAdmin && !auth.isLoading;

    return PopScope(
      canPop: !_saving || !sameAdmin,
      child: AlertDialog(
        title: Text(_isEditMode ? 'Kategoriyi Düzenle' : 'Yeni Kategori'),
        scrollable: true,
        content: sameAdmin
            ? Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      key: const ValueKey('admin_category_name_field'),
                      controller: _nameController,
                      enabled: allowed && !_saving,
                      maxLength: maxCategoryNameLength,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Kategori adı',
                        hintText: 'Örn. Ders Çalışma, Elektronik',
                      ),
                      validator: validateCategoryName,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'İlan türü',
                      style: AppTheme.bodyStrong.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final type in IlanTuru.values)
                          _TypeChoicePill(
                            pillKey: ValueKey(
                              'admin_category_type_${type.apiValue}',
                            ),
                            type: type,
                            selected: _selectedType == type,
                            enabled: allowed && !_saving,
                            onTap: () => setState(() => _selectedType = type),
                          ),
                      ],
                    ),
                    if (_error case final error?) ...[
                      const SizedBox(height: 12),
                      Text(
                        error,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              )
            : const Text('Yönetici oturumu değişti. Paneli yeniden açın.'),
        actions: [
          TextButton(
            onPressed: _saving && sameAdmin
                ? null
                : () => Navigator.of(context).pop(),
            child: Text(sameAdmin ? 'Vazgeç' : 'Kapat'),
          ),
          if (sameAdmin)
            FilledButton(
              key: const ValueKey('admin_category_submit_button'),
              onPressed: allowed && !_saving ? _submit : null,
              child: Text(
                _saving
                    ? 'Kaydediliyor…'
                    : (_isEditMode ? 'Kaydet' : 'Kategori Ekle'),
              ),
            ),
        ],
      ),
    );
  }
}

class _TypeChoicePill extends StatelessWidget {
  const _TypeChoicePill({
    required this.pillKey,
    required this.type,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final Key pillKey;
  final IlanTuru type;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (activeBg, activeBorder, activeFg, icon) = switch (type) {
      IlanTuru.sosyal => (
        AppTheme.primaryTint,
        AppTheme.primary,
        AppTheme.primaryDark,
        Icons.groups_outlined,
      ),
      IlanTuru.kayip => (
        AppTheme.lostTint,
        AppTheme.lost,
        AppTheme.lostDark,
        Icons.search_outlined,
      ),
      IlanTuru.buluntu => (
        AppTheme.foundTint,
        AppTheme.found,
        AppTheme.foundDark,
        Icons.inventory_2_outlined,
      ),
    };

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
          key: pillKey,
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? activeFg : AppTheme.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  listingTypeLabel(type),
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 13,
                    color: selected ? activeFg : AppTheme.inkSoft,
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
