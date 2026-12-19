import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/listing_photo_selection.dart';

class ListingPhotoPicker extends StatefulWidget {
  const ListingPhotoPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.picker,
    this.onPickingChanged,
  });

  final ListingPhoto? value;
  final ValueChanged<ListingPhoto?> onChanged;
  final bool enabled;
  final ImagePicker? picker;
  final ValueChanged<bool>? onPickingChanged;

  @override
  State<ListingPhotoPicker> createState() => _ListingPhotoPickerState();
}

class _ListingPhotoPickerState extends State<ListingPhotoPicker> {
  static const _maxPhotoSide = 1080.0;

  late final ImagePicker _picker = widget.picker ?? ImagePicker();
  bool _picking = false;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    if (_picking || !widget.enabled) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    widget.onPickingChanged?.call(true);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: _maxPhotoSide,
        maxHeight: _maxPhotoSide,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (!mounted || file == null) return;
      final photo = await ListingPhoto.read(file);
      if (mounted && widget.enabled) widget.onChanged(photo);
    } on ListingPhotoException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _error = switch (error.code) {
            'camera_access_denied' || 'camera_access_restricted' =>
              'Kamera izni verilmedi. Galeriden de seçim yapabilirsiniz.',
            'no_available_camera' => 'Bu cihazda kamera açılamadı.',
            'photo_access_denied' ||
            'photo_access_restricted' => 'Fotoğraflara erişim izni verilmedi.',
            _ => 'Fotoğraf seçilemedi. Tekrar deneyin.',
          };
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Fotoğraf seçilemedi. Tekrar deneyin.');
      }
    } finally {
      if (mounted) {
        setState(() => _picking = false);
        widget.onPickingChanged?.call(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final photo = widget.value;
    final enabled = widget.enabled && !_picking;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Fotoğraf (isteğe bağlı)', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(
          'JPG, PNG veya WebP · En fazla 5 MB.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        if (photo != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image(
              image: ResizeImage(
                MemoryImage(photo.bytes),
                width: 640,
                height: 640,
                policy: ResizeImagePolicy.fit,
              ),
              width: double.infinity,
              height: 144,
              fit: BoxFit.contain,
              semanticLabel: 'Seçilen fotoğrafın önizlemesi',
              errorBuilder: (_, _, _) => const Text('Önizleme açılamadı.'),
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: enabled ? () => _pick(ImageSource.gallery) : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeriden seç'),
            ),
            OutlinedButton.icon(
              onPressed: enabled ? () => _pick(ImageSource.camera) : null,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Fotoğraf çek'),
            ),
            if (photo != null)
              TextButton(
                onPressed: enabled
                    ? () {
                        setState(() => _error = null);
                        widget.onChanged(null);
                      }
                    : null,
                child: const Text('Fotoğrafı kaldır'),
              ),
          ],
        ),
        if (_picking)
          const LinearProgressIndicator(
            semanticsLabel: 'Fotoğraf hazırlanıyor',
          ),
        if (_error case final error?)
          Text(error, style: TextStyle(color: theme.colorScheme.error)),
      ],
    );
  }
}
