import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../providers/listings_provider.dart';

class ListingPhoto extends StatelessWidget {
  const ListingPhoto({
    super.key,
    required this.url,
    required this.height,
    required this.fit,
  });

  final String? url;
  final double height;
  final BoxFit fit;
  static final _apiPath = RegExp(r'^/api/ilanlar/([0-9a-fA-F-]+)/fotograf$');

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
      final session = context.select<ListingsProvider?, int?>(
        (provider) => provider?.sessionRevision,
      );
      final provider = context.read<ListingsProvider?>();
      if (provider == null) return const SizedBox.shrink();
      return _frame(
        _ProtectedListingPhoto(
          key: ValueKey((provider, session, photoId)),
          load: () => provider.getListingPhoto(photoId),
          height: height,
          fit: fit,
        ),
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

    return _frame(
      Image.network(
        image.toString(),
        width: double.infinity,
        height: height,
        fit: fit,
        semanticLabel: 'İlan fotoğrafı',
        errorBuilder: (context, error, stackTrace) => _photoError(height),
      ),
    );
  }

  Widget _frame(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
  );
}

Widget _photoError(double height) => SizedBox(
  height: height,
  child: const Center(child: Text('Fotoğraf yüklenemedi.')),
);

class _ProtectedListingPhoto extends StatefulWidget {
  const _ProtectedListingPhoto({
    super.key,
    required this.load,
    required this.height,
    required this.fit,
  });

  final Future<Uint8List> Function() load;
  final double height;
  final BoxFit fit;

  @override
  State<_ProtectedListingPhoto> createState() => _ProtectedListingPhotoState();
}

class _ProtectedListingPhotoState extends State<_ProtectedListingPhoto> {
  late final _photo = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _photo,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _photoError(widget.height);
        final bytes = snapshot.data;
        if (bytes == null) return SizedBox(height: widget.height);
        return Image.memory(
          bytes,
          width: double.infinity,
          height: widget.height,
          fit: widget.fit,
          semanticLabel: 'İlan fotoğrafı',
          errorBuilder: (context, error, stackTrace) =>
              _photoError(widget.height),
        );
      },
    );
  }
}
