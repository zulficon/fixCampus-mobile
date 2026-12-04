import 'dart:typed_data';

class ListingPhotoCache {
  static const _maxBytes = 20 * 1024 * 1024;
  static const _maxEntries = 32;
  static const _lifetime = Duration(minutes: 5);

  final _photos = <String, ({Uint8List bytes, DateTime expiresAt})>{};
  final _pending = <String, Future<Uint8List>>{};
  int _bytes = 0;

  Future<Uint8List> get(String key, Future<Uint8List> Function() load) {
    final cached = _photos.remove(key);
    if (cached != null) {
      if (DateTime.now().isBefore(cached.expiresAt)) {
        _photos[key] = cached;
        return Future.value(cached.bytes);
      }
      _bytes -= cached.bytes.lengthInBytes;
    }

    return _pending.putIfAbsent(key, () {
      late final Future<Uint8List> request;
      request = Future.sync(load)
          .then((bytes) {
            if (identical(_pending[key], request)) {
              _photos[key] = (
                bytes: bytes,
                expiresAt: DateTime.now().add(_lifetime),
              );
              _bytes += bytes.lengthInBytes;
              while (_bytes > _maxBytes || _photos.length > _maxEntries) {
                remove(_photos.keys.first);
              }
            }
            return bytes;
          })
          .whenComplete(() {
            if (identical(_pending[key], request)) _pending.remove(key);
          });
      return request;
    });
  }

  void remove(String key) {
    _pending.remove(key);
    final removed = _photos.remove(key);
    if (removed != null) _bytes -= removed.bytes.lengthInBytes;
  }

  void clear() {
    _pending.clear();
    _photos.clear();
    _bytes = 0;
  }
}
