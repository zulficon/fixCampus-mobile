import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

const maxListingPhotoBytes = 5 * 1024 * 1024;

Future<Uint8List> downloadListingPhoto(
  Dio client,
  String url, {
  required bool followRedirects,
}) async {
  const tooLarge = FormatException('Fotoğraf en fazla 5 MB olabilir.');
  final cancel = CancelToken();
  var tooLargeOnWeb = false;
  try {
    final response = await client.get<ResponseBody>(
      url,
      cancelToken: cancel,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: followRedirects,
        receiveDataWhenStatusError: false,
      ),
      // Dio's web adapter buffers the response, so stop it during download.
      onReceiveProgress: kIsWeb
          ? (received, total) {
              if (received > maxListingPhotoBytes ||
                  total > maxListingPhotoBytes) {
                tooLargeOnWeb = true;
                cancel.cancel(tooLarge);
              }
            }
          : null,
    );
    final body = response.data;
    if (response.statusCode != 200 || body == null) {
      cancel.cancel();
      throw const FormatException('Fotoğraf yanıtı geçersiz.');
    }
    final length = int.tryParse(
      response.headers.value(Headers.contentLengthHeader) ?? '',
    );
    if (length != null && length > maxListingPhotoBytes) {
      cancel.cancel(tooLarge);
      throw tooLarge;
    }

    final bytes = BytesBuilder(copy: false);
    await for (final chunk in body.stream) {
      if (bytes.length + chunk.length > maxListingPhotoBytes) {
        cancel.cancel(tooLarge);
        throw tooLarge;
      }
      bytes.add(chunk);
    }
    if (bytes.isEmpty) {
      throw const FormatException('Fotoğraf içeriği boş.');
    }
    return bytes.takeBytes();
  } on DioException {
    if (tooLargeOnWeb) throw tooLarge;
    rethrow;
  }
}
