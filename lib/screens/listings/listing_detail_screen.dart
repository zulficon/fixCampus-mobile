import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/listings_provider.dart';
import '../../routes/app_routes.dart';
import '../../security/listing_access.dart';
import '../../security/listing_mutation_policy.dart';
import '../../security/role_session_policy.dart';
import '../../security/listing_expiry_policy.dart';
import '../../widgets/listing_expiry_boundary.dart';
import '../../services/api_exception.dart';
import '../../services/complaint_service.dart';
import '../../services/listings_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/listing_photo.dart';
import '../../widgets/responsive_layout.dart';
import '../../widgets/status_badge.dart';
import 'listing_complaint_dialog.dart';

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({super.key, required this.ilan});
  final Ilan ilan;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  Ilan? _ilan;
  ApiException? _error;
  bool _loading = true;
  ListingMutation? _pendingManagementAction;
  ({String reporterId, String message})? _complaint;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final provider = context.read<ListingsProvider>();
    final session = provider.sessionRevision;
    setState(() {
      _loading = true;
      _error = null;
      _ilan = null;
    });
    try {
      final ilan = await provider.getListing(widget.ilan.id);
      if (mounted && session == provider.sessionRevision) _ilan = ilan;
    } catch (e) {
      if (mounted && session == provider.sessionRevision) {
        _error = e is ApiException
            ? e
            : const ApiException(
                ApiFailure.invalidResponse,
                'İlan yüklenemedi.',
              );
      }
    } finally {
      if (mounted) {
        setState(() {
          if (session != provider.sessionRevision) {
            _error = const ApiException(
              ApiFailure.http,
              'Oturum değişti. İlanı yeniden açın.',
            );
          }
          _loading = false;
        });
      }
    }
  }

  Future<void> _verifyAndReload() async {
    final auth = context.read<AuthProvider>();
    final owner = auth.currentUser?.id;
    if (auth.isLoading || !await auth.initialize()) return;
    if (mounted &&
        auth.isLoggedIn &&
        owner != null &&
        owner == auth.currentUser?.id) {
      await _load();
    }
  }

  Future<void> _delete() async {
    final provider = context.read<ListingsProvider>();
    if (_pendingManagementAction != null || provider.isSaving) return;
    if (!_checkAccess(ListingMutation.delete)) return;
    final session = provider.sessionRevision;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İlan silinsin mi?'),
        content: const Text('Bu ilan kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        session != provider.sessionRevision ||
        provider.isSaving ||
        _pendingManagementAction != null) {
      return;
    }
    if (!_checkAccess(ListingMutation.delete)) return;
    setState(() => _pendingManagementAction = ListingMutation.delete);
    try {
      await provider.deleteListing(widget.ilan.id);
      if (mounted && session == provider.sessionRevision) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted && session == provider.sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is ApiException ? e.message : 'İlan silinemedi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pendingManagementAction = null);
    }
  }

  Future<void> _edit() async {
    if (!_checkAccess(ListingMutation.update)) return;
    final provider = context.read<ListingsProvider>();
    final session = provider.sessionRevision;
    final revision = provider.dataRevision;
    final changed = await Navigator.pushNamed(
      context,
      AppRoutes.editListing,
      arguments: _ilan,
    );
    if (mounted &&
        session == provider.sessionRevision &&
        (changed == true || revision != provider.dataRevision)) {
      await _load();
    }
  }

  Future<void> _setLostFoundStatus() async {
    if (!_checkAccess(ListingMutation.update)) return;
    final ilan = _ilan!;
    final provider = context.read<ListingsProvider>();
    if (_pendingManagementAction != null ||
        provider.isSaving ||
        ilan.tur == IlanTuru.sosyal ||
        (ilan.durum != IlanDurumu.aktif && ilan.durum != IlanDurumu.cozuldu)) {
      return;
    }

    final resolved = ilan.durum == IlanDurumu.aktif;
    final session = provider.sessionRevision;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          resolved
              ? 'İlan çözüldü olarak işaretlensin mi?'
              : 'İlan yeniden aktif edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              resolved ? 'Çözüldü olarak işaretle' : 'Yeniden aktif et',
            ),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        session != provider.sessionRevision ||
        provider.isSaving ||
        _pendingManagementAction != null ||
        _ilan?.durum != ilan.durum) {
      return;
    }
    if (!_checkAccess(ListingMutation.update)) return;

    setState(() => _pendingManagementAction = ListingMutation.update);
    try {
      final updated = resolved
          ? await provider.resolveLostFound(ilan.id)
          : await provider.reopenLostFound(ilan.id);
      if (mounted && session == provider.sessionRevision) {
        setState(() => _ilan = updated);
      }
    } catch (error) {
      if (mounted && session == provider.sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'İlan durumu kaydedilemedi. Tekrar deneyin.',
            ),
          ),
        );
        if (error is ApiException &&
            (error.statusCode == 403 ||
                error.statusCode == 404 ||
                error.statusCode == 409)) {
          await _load();
        }
      }
    } finally {
      if (mounted) setState(() => _pendingManagementAction = null);
    }
  }

  bool _checkAccess(ListingMutation action) {
    final access = listingAccess(
      context.read<AuthProvider>(),
      action,
      listing: _loading || _error != null ? null : _ilan,
    );
    if (access == RoleAccess.allowed) return true;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(listingAccessMessage(access))));
    return false;
  }

  Future<void> _setParticipation(Ilan ilan) async {
    final provider = context.read<ListingsProvider>();
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null ||
        auth.hasSessionError ||
        auth.isLoading ||
        provider.isSaving ||
        const ListingExpiryPolicy().isExpired(ilan, DateTime.now())) {
      return;
    }
    final session = provider.sessionRevision;
    try {
      final updated = await provider.setParticipation(
        ilan.id,
        attending: !ilan.katiliyor,
      );
      if (mounted && session == provider.sessionRevision) {
        setState(() => _ilan = updated);
      }
    } catch (error) {
      if (mounted && session == provider.sessionRevision) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'Katılım güncellenemedi. Tekrar deneyin.',
            ),
          ),
        );
      }
    }
  }

  void _showParticipants(Ilan ilan) {
    final provider = context.read<ListingsProvider>();
    final session = provider.sessionRevision;
    Future<List<ListingParticipant>>? participants;

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Katılımcılar'),
        content: SizedBox(
          width: 360,
          child: FutureBuilder<List<ListingParticipant>>(
            future: participants ??= provider.getParticipants(ilan.id),
            builder: (context, snapshot) {
              if (context.watch<ListingsProvider>().sessionRevision !=
                  session) {
                return const Text('Oturum değişti. Listeyi yeniden açın.');
              }
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  heightFactor: 2,
                  child: CircularProgressIndicator(),
                );
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                return Text(
                  error is ApiException
                      ? error.message
                      : 'Katılımcılar yüklenemedi. Listeyi yeniden açın.',
                );
              }
              final items = snapshot.data!;
              if (items.isEmpty) return const Text('Henüz katılımcı yok.');
              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final participant = items[index];
                    final details = [participant.bolum, participant.sinif]
                        .whereType<String>()
                        .where((value) => value.trim().isNotEmpty)
                        .join(' · ');
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(participant.adSoyad),
                      subtitle: details.isEmpty ? null : Text(details),
                    );
                  },
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Future<void> _report(Ilan listing, ComplaintService service) async {
    final auth = context.read<AuthProvider>();
    final reporterId = auth.currentUser?.id;
    if (reporterId == null || !canReportListing(auth, listing)) return;

    final result = await showDialog<ComplaintResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ListingComplaintDialog(
        listing: listing,
        reporterId: reporterId,
        service: service,
      ),
    );
    if (!mounted || result == null || auth.currentUser?.id != reporterId) {
      return;
    }
    final message = switch (result) {
      ComplaintResult.submitted => 'Şikâyetiniz incelemeye gönderildi.',
      ComplaintResult.alreadyReported =>
        'Bu ilan için daha önce bir şikâyet gönderdiniz.',
    };
    setState(() => _complaint = (reporterId: reporterId, message: message));
    if (result == ComplaintResult.submitted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => ListingExpiryBoundary(
    items: [if (_ilan != null) _ilan!],
    builder: (context, now) => _buildAt(context, now),
  );

  Widget _buildAt(BuildContext context, DateTime now) {
    final provider = context.watch<ListingsProvider>();
    final auth = context.watch<AuthProvider>();
    final complaints = context.watch<ComplaintService?>();
    final ilan = _ilan;
    final expired =
        ilan != null && const ListingExpiryPolicy().isExpired(ilan, now);
    final canManage =
        ilan != null &&
        listingAccess(auth, ListingMutation.update, listing: ilan) ==
            RoleAccess.allowed;
    final managementBusy =
        provider.isSaving || _pendingManagementAction != null;

    final kategori = ilan != null
        ? provider.kategoriler.where((k) => k.id == ilan.kategoriId)
        : null;
    final kategoriAdi = kategori != null && kategori.isNotEmpty
        ? kategori.first.ad
        : null;

    final layout = ResponsiveLayout.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('İlan Detayı')),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!.message, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      if (_error!.statusCode == 401)
                        TextButton(
                          onPressed: auth.isLoading ? null : _verifyAndReload,
                          child: const Text('Oturumu doğrula'),
                        )
                      else if (_error!.statusCode == 403 ||
                          _error!.statusCode == 404)
                        TextButton(
                          onPressed: () => Navigator.maybePop(context),
                          child: const Text('Geri dön'),
                        )
                      else
                        TextButton(
                          onPressed: _load,
                          child: const Text('Tekrar dene'),
                        ),
                    ],
                  ),
                ),
              )
            : ilan == null
            ? const SizedBox.shrink()
            : SingleChildScrollView(
                padding: EdgeInsets.all(layout.horizontalPadding),
                child: ResponsiveContent(
                  maxWidth: 680,
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rozetler & Kategori
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusBadge.tur(tur: ilan.tur),
                      StatusBadge.durum(durum: ilan.durum),
                      if (kategoriAdi != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            kategoriAdi,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Başlık
                  Text(
                    ilan.baslik,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Oluşturulma Tarihi
                  Row(
                    children: [
                      const Icon(
                        Icons.access_time,
                        size: 14,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          DateFormat(
                            'dd.MM.yyyy, HH:mm',
                          ).format(ilan.olusturulmaTarihi.toLocal()),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  ListingPhoto(
                    url: ilan.fotografUrl,
                    height: layout.isShortLandscape ? 180 : 240,
                    fit: BoxFit.contain,
                  ),

                  // Konum ve Buluşma Zamanı Bilgi Kartı
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 18,
                              color: Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Yer: ${ilan.yer}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (ilan.bulusmaTarihi != null) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Divider(height: 1),
                          ),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                                color: Color(0xFF16A34A),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  DateFormat(
                                    'dd.MM.yyyy, HH:mm',
                                  ).format(ilan.bulusmaTarihi!.toLocal()),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Açıklama Kartı
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE4E4E7)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Açıklama',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF18181B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ilan.aciklama,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF3F3F46),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Sahiplik Eylem Çubuğu
                  if (canManage) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.manage_accounts_outlined,
                                size: 18,
                                color: Color(0xFF0F172A),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'İlanınızı Yönetin',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (ilan.tur != IlanTuru.sosyal &&
                              (ilan.durum == IlanDurumu.aktif ||
                                  ilan.durum == IlanDurumu.cozuldu)) ...[
                            AppButton(
                              label: ilan.durum == IlanDurumu.aktif
                                  ? 'Çözüldü olarak işaretle'
                                  : 'Yeniden aktif et',
                              icon: ilan.durum == IlanDurumu.aktif
                                  ? Icons.check_circle_outline
                                  : Icons.restore,
                              isLoading:
                                  _pendingManagementAction ==
                                  ListingMutation.update,
                              onPressed: managementBusy
                                  ? null
                                  : _setLostFoundStatus,
                            ),
                            const SizedBox(height: 10),
                          ],
                          AppButton(
                            label: 'İlanı Düzenle',
                            icon: Icons.edit_outlined,
                            onPressed: managementBusy ? null : _edit,
                          ),
                          const SizedBox(height: 10),
                          AppButton(
                            label: 'İlanı Sil',
                            icon: Icons.delete_outline,
                            isOutlined: true,
                            isLoading:
                                _pendingManagementAction ==
                                ListingMutation.delete,
                            onPressed: managementBusy ? null : _delete,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (ilan.tur == IlanTuru.sosyal && canManage)
                    TextButton.icon(
                      onPressed: () => _showParticipants(ilan),
                      icon: const Icon(Icons.people_outline),
                      label: Text('Katılımcı sayısı: ${ilan.katilimciSayisi}'),
                    ),

                  // Katılım Butonu (Sosyal İlanlar İçin)
                  if (expired)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Bu buluşmanın süresi doldu. Katılım kapalı.',
                      ),
                    ),
                  if (ilan.tur == IlanTuru.sosyal &&
                      ilan.durum == IlanDurumu.aktif &&
                      !expired) ...[
                    if (!canManage)
                      Text('Katılımcı sayısı: ${ilan.katilimciSayisi}'),
                    const SizedBox(height: 8),
                    AppButton(
                      label: ilan.katiliyor ? 'Katılımı Geri Al' : 'Geliyorum',
                      icon: ilan.katiliyor
                          ? Icons.undo
                          : Icons.group_add_outlined,
                      isOutlined: ilan.katiliyor,
                      onPressed:
                          auth.currentUser == null ||
                              auth.hasSessionError ||
                              auth.isLoading ||
                              provider.isSaving
                          ? null
                          : () => _setParticipation(ilan),
                    ),
                    const SizedBox(height: 10),
                  ],

                  if (complaints != null && canReportListing(auth, ilan))
                    if (_complaint?.reporterId == auth.currentUser?.id)
                      Text(_complaint!.message)
                    else
                      AppButton(
                        label: 'İlanı Şikâyet Et',
                        icon: Icons.flag_outlined,
                        isOutlined: true,
                        onPressed: () => _report(ilan, complaints),
                      ),
                  const SizedBox(height: 24),
                ],
              ),
                ),
              ),
      ),
    );
  }
}
