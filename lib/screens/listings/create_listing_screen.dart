import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/listings_provider.dart';
import '../../providers/auth_provider.dart';
import '../../security/listing_access.dart';
import '../../security/listing_mutation_policy.dart';
import '../../security/role_session_policy.dart';
import '../../theme/app_theme.dart';
import '../../validation/listing_validator.dart';
import '../../services/api_exception.dart';
import '../../services/listing_photo_selection.dart' as photo_selection;
import '../../services/listings_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/listing_photo.dart';
import '../../widgets/listing_photo_picker.dart';
import '../../widgets/listings_load_status.dart';
import '../../widgets/lost_found_tag_selector.dart';
import '../../widgets/meeting_date_time_picker.dart';
import '../../widgets/meeting_location_picker.dart';
import '../../widgets/responsive_layout.dart';

/// Mevcut ilan formunun ortak API'ye bağlanan oluşturma/düzenleme akışı.
class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({
    super.key,
    this.ilan,
    this.initialTur,
    this.nowProvider,
  });
  final Ilan? ilan;
  final IlanTuru? initialTur;
  final DateTime Function()? nowProvider;

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _baslik;
  late final TextEditingController _aciklama;
  late final TextEditingController _yer;
  late IlanTuru _tur;
  late IlanDurumu _durum;
  String? _kategoriId;
  DateTime? _tarih;
  String? _error;
  final _fieldErrors = <String, String>{};
  bool _needsSessionCheck = false;
  bool _saving = false;
  bool _pickingPhoto = false;
  bool _hadVerifiedAccess = false;
  String? _photoOwnerId;
  photo_selection.ListingPhoto? _photo;
  String? _savedListingId;
  IlanDurumu? _savedStatus;
  String? _savedPhotoUrl;
  int? _photoSession;
  static const _validator = ListingValidator();

  RoleAccess _access(AuthProvider auth) => listingAccess(
    auth,
    widget.ilan == null ? ListingMutation.create : ListingMutation.update,
    listing: widget.ilan,
  );

  @override
  void initState() {
    super.initState();
    final ilan = widget.ilan;
    _baslik = TextEditingController(text: ilan?.baslik);
    _aciklama = TextEditingController(text: ilan?.aciklama);
    _yer = TextEditingController(text: ilan?.yer);
    // Konum seçici de metni doğrudan denetleyiciye yazar.
    var lastLocation = _yer.text;
    _yer.addListener(() {
      if (_yer.text == lastLocation) return;
      lastLocation = _yer.text;
      _clearFieldError('yer');
    });
    _tur = ilan?.tur ?? widget.initialTur ?? IlanTuru.sosyal;
    _durum = ilan?.durum ?? IlanDurumu.aktif;
    _kategoriId = ilan?.kategoriId;
    _tarih = ilan?.bulusmaTarihi?.toLocal();
    _savedPhotoUrl = ilan?.fotografUrl;
    _savedStatus = ilan?.durum;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthProvider>();
    final ownerId = auth.currentUser?.id;
    final session = context.watch<ListingsProvider>().sessionRevision;
    if (ownerId != _photoOwnerId || session != _photoSession) {
      _photoOwnerId = ownerId;
      _photoSession = session;
      _resetFormErrors();
      _photo = null;
      _pickingPhoto = false;
      _savedListingId = null;
      _savedStatus = widget.ilan?.durum;
    }
    final access = _access(auth);
    if (access != RoleAccess.allowed && access != RoleAccess.checking) {
      _pickingPhoto = false;
    }
  }

  @override
  void dispose() {
    _baslik.dispose();
    _aciklama.dispose();
    _yer.dispose();
    super.dispose();
  }

  DateTime _now() =>
      widget.nowProvider != null ? widget.nowProvider!() : DateTime.now();

  void _resetFormErrors() {
    _needsSessionCheck = false;
    _error = null;
    _fieldErrors.clear();
  }

  void _selectTur(IlanTuru value) {
    if (_tur == value) return;
    setState(() {
      _tur = value;
      if (_tur == IlanTuru.sosyal) {
        _photo = null;
        _durum = widget.ilan?.durum ?? IlanDurumu.aktif;
      }
      _kategoriId = null;
      _tarih = null;
      _resetFormErrors();
    });
  }

  String get _titleHint => switch (_tur) {
    IlanTuru.sosyal => 'Örn: Final Çalışma Grubu',
    IlanTuru.kayip => 'Örn: Siyah Deri Cüzdan / Öğrenci Kartı',
    IlanTuru.buluntu => 'Örn: Mavi Şeffaf Dosya / Anahtarlık',
  };

  String get _locationHint => switch (_tur) {
    IlanTuru.sosyal => 'Örn: Merkez Kütüphane 2. Kat',
    IlanTuru.kayip => 'Örn: Mühendislik Kantini (Son görüldüğü yer)',
    IlanTuru.buluntu => 'Örn: Yemekhane Danışma (Bulunduğu / teslim yeri)',
  };

  void _onMeetingDateChanged(DateTime? date) {
    setState(() {
      _tarih = date;
      final error = date == null
          ? null
          : _validator.meetingDate(_tur, date, now: _now());
      _fieldErrors.remove('bulusmatarihi');
      if (error != null) _fieldErrors['bulusmatarihi'] = error;
    });
  }

  void _clearFieldError(String field) {
    if (_fieldErrors.containsKey(field)) {
      setState(() => _fieldErrors.remove(field));
    }
  }

  void _showSaveError(Object error, {String? fallback}) {
    if (error is ApiException && error.statusCode == 401) {
      _needsSessionCheck = true;
      _error = 'Oturum doğrulanamadı. Devam etmek için oturumunuzu doğrulayın.';
      return;
    }
    if (error is ListingApiException && error.fieldErrors.isNotEmpty) {
      final general = <String>{};
      for (final entry in error.fieldErrors.entries) {
        // API hem "Baslik" hem "request.Baslik" biçimini döndürebilir.
        final key = entry.key.split('.').last.toLowerCase();
        final messages = entry.value
            .map((m) => m.trim())
            .where((m) => m.isNotEmpty)
            .toSet();
        if (messages.isEmpty) continue;
        if (const {
              'tur',
              'baslik',
              'kategoriid',
              'yer',
              'aciklama',
            }.contains(key) ||
            (key == 'bulusmatarihi' && _tur == IlanTuru.sosyal)) {
          _fieldErrors[key] = messages.join('\n');
        } else {
          general.addAll(messages);
        }
      }
      if (general.isNotEmpty) _error = general.join('\n');
      if (_fieldErrors.isNotEmpty || general.isNotEmpty) return;
    }
    if (error is ApiException) {
      _error =
          error.kind == ApiFailure.timeout &&
              widget.ilan == null &&
              _savedListingId == null
          ? 'Yanıt zamanında gelmedi. Tekrar yayınlamadan önce İlanlarım sayfasını kontrol edin.'
          : error.message;
    } else {
      _error =
          fallback ??
          (_savedListingId != null
              ? 'Fotoğraf yüklenemedi. Tekrar deneyin.'
              : 'İlan kaydedilemedi. Tekrar deneyin.');
    }
  }

  Future<void> _checkSession() async {
    final auth = context.read<AuthProvider>();
    final owner = auth.currentUser?.id;
    if (auth.isLoading || !await auth.initialize()) return;
    if (!mounted ||
        owner != auth.currentUser?.id ||
        _access(auth) != RoleAccess.allowed) {
      return;
    }
    // Oturum kontrolü bir yazma isteğini kendiliğinden tekrarlamamalı.
    setState(() {
      _needsSessionCheck = false;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_saving || _pickingPhoto || _needsSessionCheck) return;
    final access = _access(context.read<AuthProvider>());
    if (access != RoleAccess.allowed) {
      setState(() => _error = listingAccessMessage(access));
      return;
    }
    var savedId = _savedListingId;
    final provider = context.read<ListingsProvider>();
    final photo = provider.supportsListingPhotos && _tur != IlanTuru.sosyal
        ? _photo
        : null;
    if (savedId == null) {
      if (!_form.currentState!.validate()) return;
      final dateError = _validator.meetingDate(_tur, _tarih, now: _now());
      if (dateError != null) {
        setState(() => _fieldErrors['bulusmatarihi'] = dateError);
        return;
      }
    } else if (photo == null) {
      return;
    }
    setState(() {
      _saving = true;
      _resetFormErrors();
    });
    final session = provider.sessionRevision;
    final original = widget.ilan;
    try {
      if (savedId == null) {
        final request = SaveListingRequest(
          baslik: _baslik.text,
          aciklama: _aciklama.text,
          kategoriId: _kategoriId!,
          tur: _tur,
          yer: _yer.text,
          bulusmaTarihi: _tur == IlanTuru.sosyal ? _tarih : null,
        );
        final saved = original == null
            ? await provider.createListing(request)
            : await provider.updateListing(original.id, request);
        if (!mounted || session != provider.sessionRevision) return;
        savedId = saved.id;
        _savedStatus = saved.durum;
      }
      if (original != null && _tur != IlanTuru.sosyal) {
        final currentStatus = _savedStatus ?? original.durum;
        if (_durum == IlanDurumu.cozuldu && currentStatus == IlanDurumu.aktif) {
          final resolved = await provider.resolveLostFound(savedId);
          if (!mounted || session != provider.sessionRevision) return;
          _savedStatus = resolved.durum;
        } else if (_durum == IlanDurumu.aktif &&
            currentStatus == IlanDurumu.cozuldu) {
          final reopened = await provider.reopenLostFound(savedId);
          if (!mounted || session != provider.sessionRevision) return;
          _savedStatus = reopened.durum;
        }
      }
      if (photo == null) {
        _finishSave();
        return;
      }
      setState(() => _savedListingId = savedId);
      final added = await provider.uploadListingPhoto(savedId, photo);
      if (mounted && session == provider.sessionRevision) {
        final message = !added
            ? 'İlanda zaten kayıtlı bir fotoğraf var.'
            : original == null
            ? 'İlan fotoğrafıyla yayınlandı.'
            : 'İlan ve fotoğraf kaydedildi.';
        _finishSave(photoMessage: message);
      }
    } catch (e) {
      if (mounted && session == provider.sessionRevision) {
        setState(() => _showSaveError(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _finishSave({String? photoMessage}) {
    if (widget.ilan != null) {
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (photoMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(photoMessage)));
      }
      Navigator.pop(context, true);
      return;
    }
    _baslik.clear();
    _aciklama.clear();
    _yer.clear();
    // Dropdown reset'i eski onChanged değerini geri çağırabilir.
    // Önce alanları sıfırla, ardından yeni ilan durumunu uygula.
    _form.currentState?.reset();
    setState(() {
      _kategoriId = null;
      _tarih = null;
      _resetFormErrors();
      _tur = widget.initialTur ?? IlanTuru.sosyal;
      _durum = IlanDurumu.aktif;
      _photo = null;
      _savedListingId = null;
      _savedStatus = null;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(photoMessage ?? 'İlan yayınlandı.')));
  }

  Future<void> _removeSavedPhoto() async {
    final listing = widget.ilan;
    if (listing == null || _saving || _needsSessionCheck) return;
    final provider = context.read<ListingsProvider>();
    final session = provider.sessionRevision;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıtlı fotoğraf kaldırılsın mı?'),
        content: const Text('Fotoğraf ilandan hemen kaldırılacak.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kaldır'),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        session != provider.sessionRevision ||
        _access(context.read<AuthProvider>()) != RoleAccess.allowed) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await provider.removeListingPhoto(listing.id);
      if (mounted && session == provider.sessionRevision) {
        setState(() => _savedPhotoUrl = null);
      }
    } catch (error) {
      if (mounted && session == provider.sessionRevision) {
        setState(
          () => _showSaveError(
            error,
            fallback: 'Fotoğraf kaldırılamadı. Tekrar deneyin.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = _access(context.watch<AuthProvider>());
    final keepForm =
        access == RoleAccess.allowed ||
        (access == RoleAccess.checking && _hadVerifiedAccess);
    if (access != RoleAccess.checking) {
      _hadVerifiedAccess = access == RoleAccess.allowed;
    }
    final provider = context.watch<ListingsProvider>();
    final categories = provider.kategoriler
        .where((k) => _validator.acceptsCategory(_tur, k))
        .toList();
    final selected = categories.any((k) => k.id == _kategoriId)
        ? _kategoriId
        : null;
    final waitingForPhoto = _savedListingId != null;
    final busy = _saving || provider.isSaving;
    final lockFields = busy || waitingForPhoto || _pickingPhoto;
    final showPhoto = provider.supportsListingPhotos && _tur != IlanTuru.sosyal;
    final session = provider.sessionRevision;
    final original = widget.ilan;
    final savedPhotoUrl = _savedPhotoUrl;
    final showCreateAppBar =
        widget.ilan == null && (ModalRoute.of(context)?.canPop ?? false);
    final layout = ResponsiveLayout.of(context);
    Scaffold buildForm() => Scaffold(
      appBar: widget.ilan != null
          ? AppBar(title: const Text('İlanı Düzenle'))
          : showCreateAppBar
          ? AppBar(title: const Text('Yeni İlan'))
          : null,
      body: SafeArea(
        top: false,
        bottom: widget.ilan != null || showCreateAppBar,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.all(layout.horizontalPadding),
          child: ResponsiveContent(
            maxWidth: 680,
            child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Başlık ve Açıklayıcı Kart
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(AppTheme.smallCardRadius),
                  border: Border.all(color: AppTheme.line),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.ink,
                        borderRadius: BorderRadius.circular(
                          AppTheme.iconRadius,
                        ),
                      ),
                      child: Icon(
                        widget.ilan == null
                            ? Icons.add_circle_outline
                            : Icons.edit_outlined,
                        color: AppTheme.surface,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.ilan == null
                                ? 'Yeni İlan'
                                : 'İlan Bilgileri',
                            style: AppTheme.cardTitle,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.ilan == null
                                ? 'Kampüsteki arkadaşlarınla paylaş'
                                : 'İlan detaylarını güncelleyin',
                            style: AppTheme.meta.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ListingsLoadStatus(provider: provider),

              // İlan Türü Dropdown
              DropdownButtonFormField<IlanTuru>(
                key: ValueKey(_tur),
                initialValue: _tur,
                isExpanded: true,
                decoration: InputDecoration(
                  errorText: _fieldErrors['tur'],
                  errorMaxLines: 4,
                  labelText: 'İlan türü',
                  prefixIcon: const Icon(
                    Icons.campaign_outlined,
                    size: 20,
                    color: AppTheme.muted,
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: IlanTuru.sosyal,
                    child: Text('Sosyal'),
                  ),
                  DropdownMenuItem(value: IlanTuru.kayip, child: Text('Kayıp')),
                  DropdownMenuItem(
                    value: IlanTuru.buluntu,
                    child: Text('Buluntu'),
                  ),
                ],
                onChanged: lockFields
                    ? null
                    : (value) {
                        if (value != null) _selectTur(value);
                      },
              ),
              if (_tur != IlanTuru.sosyal) ...[
                const SizedBox(height: 8),
                LostFoundTagSelector(
                  selectedTur: _tur,
                  enabled: !lockFields,
                  onSelected: _selectTur,
                ),
                if (widget.ilan != null &&
                    (_durum == IlanDurumu.aktif ||
                        _durum == IlanDurumu.cozuldu)) ...[
                  const SizedBox(height: 10),
                  LostFoundStatusSelector(
                    value: _durum,
                    tur: _tur,
                    enabled: !lockFields,
                    onChanged: (status) => setState(() => _durum = status),
                  ),
                ],
              ],
              const SizedBox(height: 12),

              // İlan Başlığı (TextFormField 0)
              TextFormField(
                controller: _baslik,
                onChanged: (_) => _clearFieldError('baslik'),
                enabled: !lockFields,
                maxLength: 150,
                decoration: InputDecoration(
                  errorText: _fieldErrors['baslik'],
                  errorMaxLines: 4,
                  labelText: 'İlan Başlığı',
                  hintText: _titleHint,
                  prefixIcon: const Icon(
                    Icons.title_outlined,
                    size: 20,
                    color: AppTheme.muted,
                  ),
                ),
                validator: _validator.title,
              ),
              const SizedBox(height: 12),

              // Kategori Dropdown
              DropdownButtonFormField<String>(
                key: ValueKey('${_tur.name}:$selected'),
                initialValue: selected,
                isExpanded: true,
                decoration: InputDecoration(
                  errorText: _fieldErrors['kategoriid'],
                  errorMaxLines: 4,
                  labelText: 'Kategori',
                  prefixIcon: const Icon(
                    Icons.category_outlined,
                    size: 20,
                    color: AppTheme.muted,
                  ),
                ),
                hint: Text(
                  categories.isEmpty
                      ? provider.isLoading
                            ? 'Kategoriler yükleniyor…'
                            : 'Uygun kategori yok'
                      : 'Kategori seçin',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                items: categories
                    .map(
                      (k) => DropdownMenuItem(
                        value: k.id,
                        child: Text(
                          k.ad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: lockFields
                    ? null
                    : (value) => setState(() {
                        _kategoriId = value;
                        _fieldErrors.remove('kategoriid');
                      }),
                validator: (_) => _validator.category(
                  selected,
                  type: _tur,
                  categories: provider.kategoriler,
                ),
              ),
              const SizedBox(height: 12),

              if (categories.isEmpty &&
                  !provider.isLoading &&
                  provider.error == null)
                TextButton(
                  onPressed: lockFields ? null : provider.load,
                  child: const Text('Kategorileri yenile'),
                ),
              // Yer (TextFormField 1)
              TextFormField(
                controller: _yer,
                enabled: !lockFields,
                maxLength: 200,
                decoration: InputDecoration(
                  errorText: _fieldErrors['yer'],
                  errorMaxLines: 4,
                  labelText: 'Yer',
                  hintText: _locationHint,
                  prefixIcon: const Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: AppTheme.muted,
                  ),
                ),
                validator: _validator.location,
              ),
              const SizedBox(height: 8),
              MeetingLocationPicker(controller: _yer, enabled: !lockFields),
              const SizedBox(height: 12),

              // Açıklama (TextFormField 2)
              TextFormField(
                controller: _aciklama,
                onChanged: (_) => _clearFieldError('aciklama'),
                enabled: !lockFields,
                maxLength: 3000,
                minLines: 3,
                maxLines: 4,
                decoration: InputDecoration(
                  errorText: _fieldErrors['aciklama'],
                  errorMaxLines: 4,
                  labelText: 'Açıklama',
                  hintText: 'Detaylı bilgi, notlar veya koşullar...',
                  prefixIcon: const Icon(
                    Icons.notes_outlined,
                    size: 20,
                    color: AppTheme.muted,
                  ),
                  alignLabelWithHint: true,
                ),
                validator: _validator.description,
              ),

              // Sosyal İlan Buluşma Zamanı
              if (_tur == IlanTuru.sosyal) ...[
                const SizedBox(height: 16),
                MeetingDateTimePicker(
                  value: _tarih,
                  enabled: !lockFields,
                  nowProvider: widget.nowProvider,
                  onChanged: _onMeetingDateChanged,
                ),
              ],
              if (showPhoto) ...[
                const SizedBox(height: 16),
                if (original != null && savedPhotoUrl != null) ...[
                  Text(
                    'Kayıtlı fotoğraf',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  ListingPhoto(
                    key: ValueKey((session, original.id, savedPhotoUrl)),
                    url: savedPhotoUrl,
                    height: 216,
                    fit: BoxFit.contain,
                  ),
                  TextButton.icon(
                    onPressed: busy || _needsSessionCheck
                        ? null
                        : _removeSavedPhoto,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Kayıtlı fotoğrafı kaldır'),
                  ),
                ] else
                  ListingPhotoPicker(
                    key: ValueKey((_photoOwnerId, session)),
                    value: _photo,
                    enabled: !busy,
                    onPickingChanged: (picking) {
                      if (session != provider.sessionRevision) return;
                      setState(() => _pickingPhoto = picking);
                    },
                    onChanged: (photo) {
                      if (session != provider.sessionRevision ||
                          _tur == IlanTuru.sosyal) {
                        return;
                      }
                      setState(() {
                        _photo = photo;
                        if (_savedListingId != null && !_needsSessionCheck) {
                          _error = null;
                        }
                      });
                    },
                  ),
              ],
              if (waitingForPhoto && !busy) ...[
                const SizedBox(height: 16),
                const Text('İlan kaydedildi. Fotoğrafı değiştirebilirsiniz.'),
              ],
              if (_fieldErrors['bulusmatarihi'] case final dateError?)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    dateError,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_error != null ||
                  _fieldErrors.keys.any((key) => key != 'bulusmatarihi')) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Color(0xFFDC2626),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error ?? 'İşaretli alanları kontrol edin.',
                          style: const TextStyle(
                            color: Color(0xFFDC2626),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              if (_needsSessionCheck)
                AppButton(
                  label: 'Oturumu doğrula',
                  icon: Icons.refresh,
                  onPressed: busy ? null : _checkSession,
                )
              else
                AppButton(
                  label: waitingForPhoto
                      ? 'Fotoğrafı tekrar yükle'
                      : widget.ilan == null
                      ? 'İlanı Yayınla'
                      : 'Değişiklikleri Kaydet',
                  icon: widget.ilan == null
                      ? Icons.check_circle_outline
                      : Icons.save_outlined,
                  large: true,
                  isLoading: busy,
                  onPressed:
                      _pickingPhoto ||
                          (waitingForPhoto
                              ? _photo == null
                              : provider.isLoading || categories.isEmpty)
                      ? null
                      : _submit,
                ),
              if (waitingForPhoto && !busy)
                TextButton(
                  onPressed: _pickingPhoto ? null : _finishSave,
                  child: Text(widget.ilan == null ? 'Yeni ilana geç' : 'Bitir'),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (keepForm)
          Offstage(
            offstage: access != RoleAccess.allowed,
            child: TickerMode(
              enabled: access == RoleAccess.allowed,
              child: buildForm(),
            ),
          ),
        if (access != RoleAccess.allowed)
          Scaffold(
            appBar: AppBar(title: const Text('İlan İşlemi')),
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    listingAccessMessage(access),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
