import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../providers/listings_provider.dart';
import '../services/listing_photo_cache.dart';
import '../services/listing_photo_download.dart';

class ListingPhoto extends StatelessWidget {
  const ListingPhoto({
    super.key,
    required this.url,
    required this.height,
    required this.fit,
    this.decodeSize = 1440,
  });

  final String? url;
  final double height;
  final BoxFit fit;
  final int decodeSize;

  static final _apiPath = RegExp(r'^/api/ilanlar/([0-9a-fA-F-]+)/fotograf$');
  static final _publicPhotos = ListingPhotoCache();
  // External URLs must use a client without the signed-in user's Bearer token.
  static final _publicClient = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final source = Uri.tryParse(url?.trim() ?? '');
    if (source == null || source.toString().isEmpty) {
      return const SizedBox.shrink();
    }
    final photoId = !source.hasScheme && !source.hasAuthority
        ? _apiPath.firstMatch(source.path)?.group(1)
        : null;
    if (photoId != null) {
      final version = context.select<ListingsProvider?, (int, int)?>(
        (provider) => provider == null
            ? null
            : (provider.sessionRevision, provider.photoRevisionOf(photoId)),
      );
      final provider = context.read<ListingsProvider?>();
      if (provider == null) return const SizedBox.shrink();
      return _frame(
        key: ValueKey((provider, version, photoId)),
        load: () => provider.getListingPhoto(photoId),
      );
    }
    final image = source.hasScheme
        ? source
        : Uri.tryParse(AppConstants.defaultApiBaseUrl)?.resolveUri(source);
    if (image == null ||
        (image.scheme != 'https' && image.scheme != 'http') ||
        image.host.isEmpty) {
      return const SizedBox.shrink();
    }

    final address = image.toString();
    return _frame(
      key: ValueKey(address),
      load: () => _publicPhotos.get(
        address,
        () =>
            downloadListingPhoto(_publicClient, address, followRedirects: true),
      ),
    );
  }

  Widget _frame({
    required Key key,
    required Future<Uint8List> Function() load,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: _ListingPhotoImage(
        key: key,
        load: load,
        height: height,
        fit: fit,
        decodeSize: decodeSize,
      ),
    ),
  );
}

class _ListingPhotoImage extends StatefulWidget {
  const _ListingPhotoImage({
    super.key,
    required this.load,
    required this.height,
    required this.fit,
    required this.decodeSize,
  });

  final Future<Uint8List> Function() load;
  final double height;
  final BoxFit fit;
  final int decodeSize;

  @override
  State<_ListingPhotoImage> createState() => _ListingPhotoImageState();
}

class _ListingPhotoImageState extends State<_ListingPhotoImage> {
  late final _photo = widget.load();

  Widget _placeholder(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: const Center(
      child: Icon(
        Icons.broken_image_outlined,
        semanticLabel: 'Fotoğraf yüklenemedi.',
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: FutureBuilder<Uint8List>(
        future: _photo,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _placeholder(context);
          final bytes = snapshot.data;
          if (bytes == null) return const SizedBox.shrink();
          return Image(
            image: ResizeImage(
              MemoryImage(bytes),
              width: widget.decodeSize,
              height: widget.decodeSize,
              policy: ResizeImagePolicy.fit,
            ),
            fit: widget.fit,
            semanticLabel: 'İlan fotoğrafı',
            errorBuilder: (context, error, stackTrace) => _placeholder(context),
          );
        },
      ),
    );
  }
}
