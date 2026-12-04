import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_exception.dart';
import '../services/listing_photo_cache.dart';
import '../services/listing_photo_selection.dart';
import '../services/listing_photos_service.dart';
import '../services/listings_service.dart';

/// Ortak Web API'den okunan ilanlar ve yalnızca onaylanan değişiklikler.
class ListingsProvider extends ChangeNotifier {
  ListingsProvider({
    ListingsService? service,
    ListingPhotosService? photoService,
  }) : _service = service,
       _photoService =
           photoService ??
           (service is ApiListingsService
               ? ListingPhotosService(service.api)
               : null);

  final ListingsService? _service;
  final _photos = ListingPhotoCache();
  final Map<String, int> _photoVersions = {};
  final ListingPhotosService? _photoService;
  List<Kategori> _kategoriler = [];
  List<Ilan> _ilanlar = [];
  List<Ilan> _myListings = [];
  bool _isLoadingMyListings = false;
  String? _myListingsError;
  int _myListingsRevision = 0;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;
  String? _error;
  String? _userId;
  int _sessionVersion = 0;
  int _dataVersion = 0;
  int _queryVersion = 0;
  bool _hasLoaded = false;
  final Map<String, Ilan> _participationUpdates = {};
  int _loadVersion = 0;

  List<Kategori> get kategoriler => List.unmodifiable(_kategoriler);
  List<Ilan> get ilanlar => List.unmodifiable(_ilanlar);
  int get dataRevision => _dataVersion;
  int get queryRevision => _queryVersion;
  bool get isInitializing => _isLoading && !_hasLoaded;
  bool get supportsListingPhotos => _photoService != null;
  int photoRevisionOf(String id) => _photoVersions[id] ?? 0;

  Ilan withCurrentParticipation(Ilan listing) {
    final updated = _participationUpdates[listing.id];
    return updated == null
        ? listing
        : listing.copyWith(
            katilimciSayisi: updated.katilimciSayisi,
            katiliyor: updated.katiliyor,
          );
  }

  int get sessionRevision => _sessionVersion;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  bool get isLoadingMyListings => _isLoadingMyListings;
  String? get myListingsError => _myListingsError;

  /// ProxyProvider güncellemesi sırasında eski hesap verisi hemen temizlenir.
  /// Bildirim ve yükleme build bittikten sonra yapılır.
  void setSession(String? userId) {
    if (_userId == userId) return;
    _userId = userId;
    final version = ++_sessionVersion;
    _photos.clear();
    _photoVersions.clear();
    ++_loadVersion;
    _ilanlar = [];
    _hasLoaded = false;
    _participationUpdates.clear();
    _myListings = [];
    _myListingsError = null;
    _isLoadingMyListings = false;
    _kategoriler = [];
    _error = null;
    _isSaving = false;
    _isLoading = userId != null;
    Future.microtask(() async {
      if (!_isCurrent(version)) return;
      _notify();
      if (userId != null) await Future.wait([load(), loadMyListings()]);
    });
  }

  List<Ilan> get radarListings => _ilanlar
      .where((i) => i.tur == IlanTuru.sosyal && i.durum == IlanDurumu.aktif)
      .toList();

  List<Ilan> getLostFoundListings({IlanTuru? turFilter}) => _ilanlar.where((i) {
    final lostFound = i.tur == IlanTuru.kayip || i.tur == IlanTuru.buluntu;
    return lostFound && (turFilter == null || i.tur == turFilter);
  }).toList();

  List<Ilan> getUserListings(String? userId) =>
      userId != null && userId == _userId ? List.of(_myListings) : const [];

  Future<void> loadMyListings() async {
    final userId = _userId;
    if (userId == null || _isLoadingMyListings || _disposed) return;
    final session = _sessionVersion;
    _isLoadingMyListings = true;
    _myListingsError = null;
    _notify();
    try {
      final service = _requireService();
      while (_isCurrent(session)) {
        final revision = _myListingsRevision;
        final items = await service.getMyListings();
        if (!_isCurrent(session)) return;
        // İstek sürerken yapılan değişikliği eski yanıtla ezme.
        if (revision != _myListingsRevision) continue;
        _myListings = items
            .where(
              (item) =>
                  item.sahipId == userId && item.durum != IlanDurumu.gizli,
            )
            .toList();
        break;
      }
    } catch (error) {
      if (_isCurrent(session)) _myListingsError = _message(error);
    } finally {
      if (_isCurrent(session)) {
        _isLoadingMyListings = false;
        _notify();
      }
    }
  }

  Future<bool> load() async {
    final session = _sessionVersion;
    final load = ++_loadVersion;
    final data = _dataVersion;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final service = _requireService();
      // İkisi de başarılı olmadan eski listeyi kısmen değiştirme.
      final results = await Future.wait<Object>([
        service.getCategories(),
        service.getListings(),
      ]);
      if (!_isCurrent(session) || load != _loadVersion) return false;
      _kategoriler = results[0] as List<Kategori>;
      if (data == _dataVersion) {
        _ilanlar = List.of(results[1] as List<Ilan>);
        _participationUpdates.clear();
        ++_dataVersion;
        if (_hasLoaded) ++_queryVersion;
      }
      _hasLoaded = true;
      return true;
    } catch (e) {
      if (_isCurrent(session) && load == _loadVersion) _error = _message(e);
      return false;
    } finally {
      if (_isCurrent(session) && load == _loadVersion) {
        _isLoading = false;
        _notify();
      }
    }
  }

  /// Filtreli sonuçları ortak akış listesinin yerine yazmaz.
  /// Ekran, filtre değişince ListingQuery(page: 1, ...) ile tekrar sorgular.
  Future<ListingPage> searchListings(ListingQuery query) async {
    final session = _sessionVersion;
    final data = _dataVersion;
    final result = await _requireService().searchListings(query);
    _checkSession(session);
    if (data == _dataVersion) {
      for (final listing in result.items) {
        if (_participationUpdates.containsKey(listing.id)) {
          _participationUpdates[listing.id] = listing;
        }
      }
    }
    return result;
  }

  Future<Ilan> getListing(String id) async {
    final session = _sessionVersion;
    final data = _dataVersion;
    try {
      final ilan = await _requireService().getListing(id);
      _checkSession(session);
      // Önceden başlayan detay isteği yeni güncellemeyi ezmesin.
      if (data == _dataVersion) {
        _upsert(ilan);
        _notify();
      }
      return ilan;
    } on ListingApiException catch (e) {
      if (_isCurrent(session) && data == _dataVersion && e.statusCode == 404) {
        _removeListing(id);
        _notify();
      }
      rethrow;
    }
  }

  Future<Ilan> createListing(SaveListingRequest request) =>
      _save(() => _requireService().createListing(request), _applyListing);

  Future<Uint8List> getListingPhoto(String id) {
    final session = _sessionVersion;
    return _photos.get(id, () async {
      _checkSession(session);
      final bytes = await _requireService().getListingPhoto(id);
      _checkSession(session);
      return bytes;
    });
  }

  Future<Ilan> updateListing(String id, SaveListingRequest request) =>
      _save(() => _requireService().updateListing(id, request), _applyListing);

  /// False dönerse sunucu bu ilanda zaten kayıtlı bir fotoğraf olduğunu doğruladı.
  Future<bool> uploadListingPhoto(String id, ListingPhoto photo) async {
    final photos = _requirePhotoService();
    final session = _sessionVersion;
    final result = await _save(() async {
      try {
        return (url: await photos.upload(id, photo), added: true);
      } on ApiException catch (error) {
        if (error.statusCode != 409) rethrow;
        _checkSession(session);
        // Başarılı isteğin yanıtı kaybolmuş olabilir. İlandaki kaydı doğrula.
        final listing = await _requireService().getListing(id);
        final url = listing.fotografUrl;
        if (url == null) rethrow;
        return (url: url, added: false);
      }
    }, (result) => _applyPhotoUrl(id, result.url));
    return result.added;
  }

  Future<void> removeListingPhoto(String id) => _save<void>(
    () => _requirePhotoService().delete(id),
    (_) => _applyPhotoUrl(id, null),
  );

  Future<void> deleteListing(String id) => _save<void>(
    () => _requireService().deleteListing(id),
    (_) => _removeListing(id),
  );

  Future<T> _save<T>(
    Future<T> Function() action,
    void Function(T) apply, {
    bool refreshQueries = true,
  }) async {
    if (_isSaving) {
      throw const ApiException(ApiFailure.http, 'Devam eden işlemi bekleyin.');
    }
    final session = _sessionVersion;
    _isSaving = true;
    _notify();
    try {
      final result = await action();
      _checkSession(session);
      ++_dataVersion;
      if (refreshQueries) ++_queryVersion;
      apply(result);
      return result;
    } finally {
      if (_isCurrent(session)) {
        _isSaving = false;
        _notify();
      }
    }
  }

  void _upsert(Ilan ilan) {
    final index = _ilanlar.indexWhere((i) => i.id == ilan.id);
    if (index < 0) {
      _ilanlar = [ilan, ..._ilanlar];
    } else {
      if (_ilanlar[index].fotografUrl != ilan.fotografUrl) {
        _photos.remove(ilan.id);
        _photoVersions[ilan.id] = (_photoVersions[ilan.id] ?? 0) + 1;
      }
      _ilanlar[index] = ilan;
    }
  }

  void _applyListing(Ilan listing) {
    _participationUpdates.remove(listing.id);
    _upsert(listing);
    if (listing.sahipId != _userId) return;
    ++_myListingsRevision;
    _myListings.removeWhere((item) => item.id == listing.id);
    if (listing.durum != IlanDurumu.gizli) _myListings.insert(0, listing);
  }

  void _applyPhotoUrl(String id, String? url) {
    _photos.remove(id);
    _photoVersions[id] = (_photoVersions[id] ?? 0) + 1;
    ++_myListingsRevision;
    for (final listings in [_ilanlar, _myListings]) {
      final index = listings.indexWhere((listing) => listing.id == id);
      if (index >= 0) {
        listings[index] = listings[index].copyWith(
          fotografUrl: url,
          clearFotografUrl: url == null,
        );
      }
    }
  }

  void _removeListing(String id) {
    _photos.remove(id);
    _photoVersions.remove(id);
    _participationUpdates.remove(id);
    _ilanlar.removeWhere((item) => item.id == id);
    ++_myListingsRevision;
    _myListings.removeWhere((item) => item.id == id);
  }

  ListingsService _requireService() =>
      _service ??
      (throw const ApiException(
        ApiFailure.connection,
        'İlan servisi yapılandırılmamış.',
      ));

  ListingPhotosService _requirePhotoService() =>
      _photoService ??
      (throw const ApiException(
        ApiFailure.connection,
        'Fotoğraf servisi yapılandırılmamış.',
      ));

  bool _isCurrent(int version) => !_disposed && version == _sessionVersion;

  void _checkSession(int version) {
    if (!_isCurrent(version)) {
      throw const ApiException(
        ApiFailure.http,
        'Oturum değişti. Yeniden deneyin.',
      );
    }
  }

  static String _message(Object error) => error is ApiException
      ? error.message
      : 'İlanlar yüklenemedi. Tekrar deneyin.';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<List<ListingParticipant>> getParticipants(String id) async {
    final session = _sessionVersion;
    final result = await _requireService().getParticipants(id);
    _checkSession(session);
    return result;
  }

  Future<Ilan> resolveLostFound(String id) =>
      _save(() => _requireService().resolveLostFound(id), _applyListing);

  Future<Ilan> reopenLostFound(String id) =>
      _save(() => _requireService().reopenLostFound(id), _applyListing);

  Future<Ilan> setParticipation(String id, {required bool attending}) => _save(
    () => _requireService().setParticipation(id, attending: attending),
    (listing) {
      _applyListing(listing);
      _participationUpdates[listing.id] = listing;
    },
    refreshQueries: false,
  );

  @override
  void dispose() {
    _disposed = true;
    _photos.clear();
    _photoVersions.clear();
    super.dispose();
  }
}
