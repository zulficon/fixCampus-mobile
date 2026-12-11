import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:image_picker/image_picker.dart';

/// Doğrulanmış fotoğraf taslağı. Seçim yapılınca ağ isteği gönderilmez.
class ListingPhoto {
  ListingPhoto._(this.bytes, this.contentType);

  static const maxBytes = 5 * 1024 * 1024;
  static const _maxPixels = 32000000;
  final Uint8List bytes;
  final String contentType;

  static Future<ListingPhoto> read(
    XFile file, {
    @visibleForTesting bool? useWebDecoder,
  }) async {
    if (await file.length() > maxBytes) {
      throw const ListingPhotoException('Fotoğraf en fazla 5 MB olabilir.');
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > maxBytes) {
      throw const ListingPhotoException('Fotoğraf en fazla 5 MB olabilir.');
    }
    final type = _contentType(bytes);
    if (type == null) {
      throw const ListingPhotoException('JPG, PNG veya WebP fotoğraf seçin.');
    }

    if (useWebDecoder ?? kIsWeb) {
      await _validateWithCodec(bytes);
      return ListingPhoto._(bytes.asUnmodifiableView(), type);
    }

    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width * descriptor.height > _maxPixels) {
        throw const ListingPhotoException('Fotoğrafın çözünürlüğü çok yüksek.');
      }
      // Dosya imzası doğru olsa bile bozuk bir fotoğrafı önizlemeye alma.
      final landscape = descriptor.width >= descriptor.height;
      codec = await descriptor.instantiateCodec(
        targetWidth: landscape && descriptor.width > 640 ? 640 : null,
        targetHeight: !landscape && descriptor.height > 640 ? 640 : null,
      );
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } on ListingPhotoException {
      rethrow;
    } catch (_) {
      throw const ListingPhotoException('Fotoğraf açılamadı.');
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
    return ListingPhoto._(bytes.asUnmodifiableView(), type);
  }

  /// Flutter Web'de `ImageDescriptor.width`/`height` desteklenmediği için
  /// görsel `instantiateImageCodec` üzerinden çözülüp doğrulanır.
  static Future<void> _validateWithCodec(Uint8List bytes) async {
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      try {
        if (frame.image.width * frame.image.height > _maxPixels) {
          throw const ListingPhotoException(
            'Fotoğrafın çözünürlüğü çok yüksek.',
          );
        }
      } finally {
        frame.image.dispose();
      }
    } on ListingPhotoException {
      rethrow;
    } catch (_) {
      throw const ListingPhotoException('Fotoğraf açılamadı.');
    } finally {
      codec?.dispose();
    }
  }

  static String? _contentType(Uint8List bytes) {
    bool matches(List<int> signature, [int offset = 0]) {
      if (bytes.length < offset + signature.length) return false;
      for (var i = 0; i < signature.length; i++) {
        if (bytes[offset + i] != signature[i]) return false;
      }
      return true;
    }

    if (matches(const [0xff, 0xd8, 0xff])) return 'image/jpeg';
    if (matches(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) {
      return 'image/png';
    }
    if (matches(const [0x52, 0x49, 0x46, 0x46]) &&
        matches(const [0x57, 0x45, 0x42, 0x50], 8)) {
      return 'image/webp';
    }
    return null;
  }
}

class ListingPhotoException implements Exception {
  const ListingPhotoException(this.message);
  final String message;
}
