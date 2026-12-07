import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fixcampus_mobile/services/listing_photo_selection.dart';
import 'package:fixcampus_mobile/widgets/listing_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

const _redPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4xcDwHwAE7AH6dJkNrQAAAABJRU5ErkJggg==';
const _bluePng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYPj1HwAC+AH6MoIxDAAAAABJRU5ErkJggg==';

class _Picker extends ImagePicker {
  final sources = <ImageSource>[];
  final resizeOptions = <(double?, double?, int?)>[];
  XFile? next;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    sources.add(source);
    resizeOptions.add((maxWidth, maxHeight, imageQuality));
    return next;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Limit ve dosyanın gerçek biçimi kontrol edilir', () async {
    final disguised = XFile.fromData(
      Uint8List.fromList([1, 2, 3]),
      name: 'photo.png',
      mimeType: 'image/png',
    );
    const limit = 5 * 1024 * 1024;
    final oversize = XFile.fromData(Uint8List(limit + 1));
    final truncated = XFile.fromData(base64Decode(_redPng).sublist(0, 12));
    for (final file in [disguised, oversize, truncated]) {
      await expectLater(
        ListingPhoto.read(file),
        throwsA(isA<ListingPhotoException>()),
      );
    }
    final atLimit = XFile.fromData(base64Decode(_redPng), length: limit);
    expect((await ListingPhoto.read(atLimit)).contentType, 'image/png');
    expect(
      (await ListingPhoto.read(atLimit, useWebDecoder: true)).contentType,
      'image/png',
    );
    await expectLater(
      ListingPhoto.read(truncated, useWebDecoder: true),
      throwsA(
        isA<ListingPhotoException>().having(
          (e) => e.message,
          'message',
          'Fotoğraf açılamadı.',
        ),
      ),
    );
  });

  testWidgets('Kamera seçimi galerinin yerini alır, iptal ve hatada korunur', (
    tester,
  ) async {
    final picker = _Picker();
    ListingPhoto? selected;
    Completer<void>? accepted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => ListingPhotoPicker(
              picker: picker,
              value: selected,
              onChanged: (photo) {
                setState(() => selected = photo);
                accepted?.complete();
              },
            ),
          ),
        ),
      ),
    );
    Future<void> pick(String label, String png) async {
      picker.next = XFile.fromData(base64Decode(png));
      await tester.runAsync(() async {
        final selection = accepted = Completer<void>();
        await tester.tap(find.text(label));
        await selection.future.timeout(const Duration(seconds: 5));
        accepted = null;
      });
      await tester.pumpAndSettle();
    }

    await pick('Galeriden seç', _redPng);
    expect(selected?.bytes, base64Decode(_redPng));
    await pick('Fotoğraf çek', _bluePng);
    expect(picker.sources, [ImageSource.gallery, ImageSource.camera]);
    expect(picker.resizeOptions, [(1080.0, 1080.0, 85), (1080.0, 1080.0, 85)]);
    expect(selected?.bytes, base64Decode(_bluePng));
    expect(find.byType(Image), findsOneWidget);

    picker.next = null;
    await tester.tap(find.text('Galeriden seç'));
    await tester.pumpAndSettle();
    expect(selected?.bytes, base64Decode(_bluePng));

    picker.next = XFile.fromData(Uint8List.fromList([0, 3, 7]));
    await tester.tap(find.text('Galeriden seç'));
    await tester.pumpAndSettle();
    expect(find.text('JPG, PNG veya WebP fotoğraf seçin.'), findsOneWidget);
    expect(selected?.bytes, base64Decode(_bluePng));

    await tester.tap(find.text('Fotoğrafı kaldır'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
