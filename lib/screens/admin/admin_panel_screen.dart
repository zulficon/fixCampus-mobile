import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/listings_provider.dart';
import '../../security/role_session_policy.dart';
import '../../services/admin_service.dart';
import '../../services/api_exception.dart';
import '../../theme/app_theme.dart';
import 'admin_categories_tab.dart';
import 'admin_category_dialog.dart';
import 'admin_complaints_tab.dart';

/// Yönetici Paneli — Şikâyet inceleme (kapatma / ilanı gizleme) ve kategori yönetimi.
class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key, this.adminService});

  /// Testlerde veya özel kurulumlarda `Provider<AdminService?>` yerine verilebilir.
  final AdminService? adminService;

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  SikayetDurumu _selectedComplaintStatus = SikayetDurumu.bekliyor;
  List<AdminComplaint> _complaints = const [];
  bool _loadingComplaints = false;
  String? _complaintsError;
  String? _busyComplaintId;
  int _complaintsRequestId = 0;

  IlanTuru? _selectedCategoryType;
  String? _busyCategoryId;

  String? _activeAdminId;
  bool _hadVerifiedAdmin = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  AdminService? _resolveAdminService(BuildContext context) {
    if (widget.adminService != null) return widget.adminService;
    try {
      return context.read<AdminService?>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  RoleAccess _evaluateAccess(AuthProvider auth) =>
      const RoleSessionPolicy().evaluate(
        hasSession: auth.isLoggedIn,
        isLoading: auth.isLoading,
        profile: auth.currentUser,
        hasError: auth.hasSessionError,
        adminOnly: true,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthProvider>();
    final access = _evaluateAccess(auth);
    final userId = access == RoleAccess.allowed ? auth.currentUser?.id : null;

    if (access != RoleAccess.allowed && access != RoleAccess.checking) {
      if (_activeAdminId != null || _complaints.isNotEmpty) {
        _resetAdminState();
      }
      return;
    }

    if (userId != null && userId != _activeAdminId) {
      _activeAdminId = userId;
      _complaints = const [];
      _complaintsError = null;
      _busyComplaintId = null;
      _busyCategoryId = null;
      unawaited(Future.microtask(_loadInitialData));
    }
  }

  void _resetAdminState() {
    _activeAdminId = null;
    _hadVerifiedAdmin = false;
    ++_complaintsRequestId;
    _complaints = const [];
    _loadingComplaints = false;
    _complaintsError = null;
    _busyComplaintId = null;
    _busyCategoryId = null;
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    final listings = context.read<ListingsProvider>();
    final tasks = <Future<void>>[_loadComplaints()];
    if (listings.kategoriler.isEmpty && !listings.isLoading) {
      tasks.add(listings.load().then((_) {}));
    }
    await Future.wait(tasks);
  }

  bool _isSameAdminSession(String expectedAdminId) {
    if (!mounted) return false;
    final auth = context.read<AuthProvider>();
    return _evaluateAccess(auth) == RoleAccess.allowed &&
        auth.currentUser?.id == expectedAdminId;
  }

  Future<void> _loadComplaints({SikayetDurumu? status}) async {
    final service = _resolveAdminService(context);
    final adminId = _activeAdminId;
    final targetStatus = status ?? _selectedComplaintStatus;
    if (service == null || adminId == null || !_isSameAdminSession(adminId)) {
      return;
    }

    final requestId = ++_complaintsRequestId;
    setState(() {
      _selectedComplaintStatus = targetStatus;
      _loadingComplaints = true;
      _complaintsError = null;
    });

    try {
      final items = await service.getComplaints(durum: targetStatus);
      if (!mounted ||
          requestId != _complaintsRequestId ||
          !_isSameAdminSession(adminId)) {
        return;
      }
      setState(() {
        _complaints = items;
        _loadingComplaints = false;
      });
    } catch (error) {
      if (!mounted ||
          requestId != _complaintsRequestId ||
          !_isSameAdminSession(adminId)) {
        return;
      }
      setState(() {
        _complaintsError = error is ApiException
            ? error.message
            : 'Şikâyetler yüklenemedi. Tekrar deneyin.';
        _loadingComplaints = false;
      });
    }
  }

  Future<void> _refreshCategories() async {
    final adminId = _activeAdminId;
    if (adminId == null || !_isSameAdminSession(adminId)) return;
    await context.read<ListingsProvider>().load();
  }

  Future<void> _refreshActiveTab() async {
    if (_tabController.index == 0) {
      await _loadComplaints();
    } else {
      await _refreshCategories();
    }
  }

  Future<void> _confirmAndReviewComplaint(
    AdminComplaint complaint, {
    required bool hideListing,
  }) async {
    final service = _resolveAdminService(context);
    final adminId = _activeAdminId;
    if (service == null ||
        adminId == null ||
        _busyComplaintId != null ||
        !_isSameAdminSession(adminId)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(hideListing ? 'İlanı gizle' : 'İncelemeyi kapat'),
        content: Text(
          hideListing
              ? '“${complaint.ilanBaslik}” ilanı tüm öğrencilerden gizlenecek ve şikâyet incelendi olarak kapatılacak. Onaylıyor musunuz?'
              : '“${complaint.ilanBaslik}” için gönderilen şikâyet incelendi olarak kapatılacak, ilan yayında kalacak. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: ValueKey(
              hideListing
                  ? 'admin_confirm_hide_${complaint.id}'
                  : 'admin_confirm_close_${complaint.id}',
            ),
            style: hideListing
                ? FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(hideListing ? 'İlanı Gizle' : 'İncelemeyi Kapat'),
          ),
        ],
      ),
    );

    if (confirmed != true || !_isSameAdminSession(adminId)) return;

    setState(() => _busyComplaintId = complaint.id);
    try {
      final updated = await service.reviewComplaint(
        complaint.id,
        hideListing: hideListing,
      );
      if (!_isSameAdminSession(adminId)) return;

      setState(() {
        if (_selectedComplaintStatus == SikayetDurumu.bekliyor) {
          _complaints = _complaints
              .where((item) => item.id != complaint.id)
              .toList(growable: false);
        } else {
          _complaints = [
            for (final item in _complaints)
              if (item.id == complaint.id) updated else item,
          ];
        }
      });

      if (hideListing && mounted) {
        final listings = context.read<ListingsProvider>();
        unawaited(listings.load());
        unawaited(listings.loadMyListings());
      }

      if (mounted) {
        _showSnackBar(
          hideListing
              ? 'İlan gizlendi ve şikâyet kapatıldı.'
              : 'Şikâyet incelendi olarak kapatıldı.',
        );
      }
    } catch (error) {
      if (mounted && _isSameAdminSession(adminId)) {
        _showSnackBar(
          error is ApiException
              ? error.message
              : 'Şikâyet işlemi tamamlanamadı. Tekrar deneyin.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyComplaintId = null);
      }
    }
  }

  Future<void> _openCategoryDialog({Kategori? existing}) async {
    final service = _resolveAdminService(context);
    final adminId = _activeAdminId;
    if (service == null || adminId == null || !_isSameAdminSession(adminId)) {
      return;
    }

    final saved = await showDialog<Kategori>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdminCategoryDialog(
        service: service,
        adminUserId: adminId,
        initialCategory: existing,
      ),
    );

    if (saved == null || !_isSameAdminSession(adminId)) return;

    await _refreshCategories();
    if (!mounted) return;
    _showSnackBar(
      existing == null
          ? '“${saved.ad}” kategorisi eklendi.'
          : '“${saved.ad}” kategorisi güncellendi.',
    );
  }

  Future<void> _confirmAndDeleteCategory(Kategori category) async {
    final service = _resolveAdminService(context);
    final adminId = _activeAdminId;
    if (service == null ||
        adminId == null ||
        _busyCategoryId != null ||
        !_isSameAdminSession(adminId)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kategoriyi sil'),
        content: Text(
          '“${category.ad}” kategorisi silinecek. Bu kategoriye bağlı ilanlar varsa silme işlemi reddedilebilir. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: ValueKey('admin_confirm_delete_category_${category.id}'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true || !_isSameAdminSession(adminId)) return;

    setState(() => _busyCategoryId = category.id);
    try {
      await service.deleteCategory(category.id);
      if (!_isSameAdminSession(adminId)) return;
      await _refreshCategories();
      if (!mounted) return;
      _showSnackBar('“${category.ad}” kategorisi silindi.');
    } catch (error) {
      if (mounted && _isSameAdminSession(adminId)) {
        _showSnackBar(
          error is ApiException
              ? error.message
              : 'Kategori silinemedi. Tekrar deneyin.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyCategoryId = null);
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final listings = context.watch<ListingsProvider>();
    final access = _evaluateAccess(auth);
    final keepPanel =
        access == RoleAccess.allowed ||
        (access == RoleAccess.checking && _hadVerifiedAdmin);
    if (access != RoleAccess.checking) {
      _hadVerifiedAdmin = access == RoleAccess.allowed;
    }

    if (!keepPanel) {
      return _UnauthorizedAdminView(access: access);
    }

    final hasService = _resolveAdminService(context) != null;
    final pendingCount =
        _selectedComplaintStatus == SikayetDurumu.bekliyor &&
            !_loadingComplaints &&
            _complaintsError == null
        ? _complaints.length
        : null;

    final panelScaffold = Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Flexible(
              child: Text('Yönetici Paneli', overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.ink,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text('YÖNETİCİ', style: AppTheme.adminLabel),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('admin_refresh_button'),
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshActiveTab,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.primary,
          labelColor: AppTheme.ink,
          unselectedLabelColor: AppTheme.muted,
          labelStyle: AppTheme.bodyStrong.copyWith(fontSize: 13.5),
          unselectedLabelStyle: AppTheme.meta.copyWith(fontSize: 13.5),
          tabs: [
            Tab(
              key: const ValueKey('admin_tab_complaints'),
              text: pendingCount != null && pendingCount > 0
                  ? 'Şikâyetler ($pendingCount)'
                  : 'Şikâyetler',
            ),
            Tab(
              key: const ValueKey('admin_tab_categories'),
              text: listings.kategoriler.isNotEmpty
                  ? 'Kategoriler (${listings.kategoriler.length})'
                  : 'Kategoriler',
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: TabBarView(
        controller: _tabController,
        children: [
          AdminComplaintsTab(
            hasService: hasService,
            selectedStatus: _selectedComplaintStatus,
            complaints: _complaints,
            isLoading: _loadingComplaints,
            error: _complaintsError,
            busyComplaintId: _busyComplaintId,
            onStatusChanged: (status) {
              if (status == _selectedComplaintStatus &&
                  _complaintsError == null) {
                return;
              }
              unawaited(_loadComplaints(status: status));
            },
            onRefresh: () => _loadComplaints(),
            onDismissComplaint: (complaint) =>
                unawaited(_confirmAndReviewComplaint(
                  complaint,
                  hideListing: false,
                )),
            onHideListing: (complaint) =>
                unawaited(_confirmAndReviewComplaint(
                  complaint,
                  hideListing: true,
                )),
          ),
          AdminCategoriesTab(
            hasService: hasService,
            categories: listings.kategoriler,
            selectedType: _selectedCategoryType,
            isLoading: listings.isLoading,
            error: listings.error,
            busyCategoryId: _busyCategoryId,
            onTypeChanged: (type) =>
                setState(() => _selectedCategoryType = type),
            onRefresh: _refreshCategories,
            onCreateCategory: () => unawaited(_openCategoryDialog()),
            onEditCategory: (category) =>
                unawaited(_openCategoryDialog(existing: category)),
            onDeleteCategory: (category) =>
                unawaited(_confirmAndDeleteCategory(category)),
          ),
        ],
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: access != RoleAccess.allowed,
          child: TickerMode(
            enabled: access == RoleAccess.allowed,
            child: panelScaffold,
          ),
        ),
        if (access == RoleAccess.checking)
          const Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text(
                        'Oturum ve rol doğrulanıyor.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _UnauthorizedAdminView extends StatelessWidget {
  const _UnauthorizedAdminView({required this.access});

  final RoleAccess access;

  @override
  Widget build(BuildContext context) {
    final isChecking = access == RoleAccess.checking;
    return Scaffold(
      appBar: AppBar(
        title: Text(isChecking ? 'Doğrulanıyor' : 'Yetkisiz Erişim'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: isChecking
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text(
                        'Oturum ve rol doğrulanıyor.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  )
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.gpp_bad_outlined,
                          size: 56,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Erişim İzniniz Yok',
                          textAlign: TextAlign.center,
                          style: AppTheme.section,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Bu panel yalnızca Yönetici rolündeki hesaplar tarafından görüntülenebilir.',
                          textAlign: TextAlign.center,
                          style: AppTheme.body.copyWith(color: AppTheme.muted),
                        ),
                        const SizedBox(height: 20),
                        if (Navigator.canPop(context))
                          OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Geri Dön'),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
