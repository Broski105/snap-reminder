import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Shrinks a photo to a small JPEG (about 50-150 KB) so it fits inside a
/// Firestore document and keeps the app light.
Uint8List compressPhoto(Uint8List bytes, {int maxSide = 720, int quality = 70}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  final oriented = img.bakeOrientation(decoded);
  final resized = oriented.width >= oriented.height
      ? (oriented.width > maxSide ? img.copyResize(oriented, width: maxSide) : oriented)
      : (oriented.height > maxSide ? img.copyResize(oriented, height: maxSide) : oriented);
  return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
}
