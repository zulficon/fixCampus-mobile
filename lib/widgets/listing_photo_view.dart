import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/listings_provider.dart';

class ListingPhotoView extends StatefulWidget {
  const ListingPhotoView({super.key, required this.listingId});

  final String listingId;

  @override
  State<ListingPhotoView> createState() => _ListingPhotoViewState();
}

class _ListingPhotoViewState extends State<ListingPhotoView> {
  late Future<Uint8List?> _photo = _load();

  Future<Uint8List?> _load() =>
      context.read<ListingsProvider>().getListingPhoto(widget.listingId);

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _photo,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator(
          semanticsLabel: 'Fotoğraf yükleniyor',
        );
      }
      if (snapshot.hasError) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('İlan fotoğrafı açılamadı.'),
            TextButton(
              onPressed: () => setState(() => _photo = _load()),
              child: const Text('Fotoğrafı yeniden yükle'),
            ),
          ],
        );
      }
      final bytes = snapshot.data;
      if (bytes == null) return const Text('Kayıtlı fotoğraf bulunamadı.');
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image(
          image: ResizeImage(
            MemoryImage(bytes),
            width: 960,
            height: 960,
            policy: ResizeImagePolicy.fit,
          ),
          width: double.infinity,
          height: 216,
          fit: BoxFit.contain,
          semanticLabel: 'İlan fotoğrafı',
          errorBuilder: (_, _, _) => const Text('İlan fotoğrafı açılamadı.'),
        ),
      );
    },
  );
}
