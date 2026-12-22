import 'dart:typed_data';
import 'package:image/image.dart' as img;

const ccMaxImageBytes = 300 * 1024;
const ccTargetImageBytes = 280 * 1024;
const ccMaxInputBytes = 32 * 1024 * 1024;
class CcOptimizedImage {
  final Uint8List bytes;
  final String extension;
  final String mime;
  const CcOptimizedImage(this.bytes, this.extension, this.mime);
}

CcOptimizedImage ccOptimizeImage(Uint8List input) {
  if (input.isEmpty || input.length > ccMaxInputBytes) {
    throw StateError('Select a supported image smaller than 32 MB for optimization.');
  }
  final decoder = img.findDecoderForData(input);
  if (decoder == null || (decoder is! img.JpegDecoder && decoder is! img.PngDecoder && decoder is! img.WebPDecoder)) {
    throw StateError('Unsupported image. Please select JPEG, PNG or WebP.');
  }
  final info = decoder.startDecode(input);
  if (info == null || info.width * info.height > 40000000) {
    throw StateError('Image cannot be decoded safely. Select a smaller image.');
  }
  final decoded = decoder.decode(input);
  if (decoded == null) throw StateError('Unsupported or damaged image.');
  var image = img.bakeOrientation(decoded);
  if (image.numFrames > 1) throw StateError('Please select a still image, not an animated image.');
  // Keep original supported bytes if already within the bucket limit.
  if (input.length <= ccMaxImageBytes) {
    if (decoder is img.JpegDecoder) return CcOptimizedImage(input, 'jpg', 'image/jpeg');
    if (decoder is img.PngDecoder) return CcOptimizedImage(input, 'png', 'image/png');
    return CcOptimizedImage(input, 'webp', 'image/webp');
  }
  final alpha = image.hasAlpha;
  for (var step = 0; step < 10; step++) {
    if (alpha) {
      final bytes = img.encodePng(image);
      if (bytes.length <= ccTargetImageBytes) return CcOptimizedImage(bytes, 'png', 'image/png');
    } else {
      for (final quality in [92, 85, 78, 70, 60]) {
        final bytes = img.encodeJpg(image, quality: quality);
        if (bytes.length <= ccTargetImageBytes) return CcOptimizedImage(bytes, 'jpg', 'image/jpeg');
      }
    }
    if (image.width <= 320 && image.height <= 320) break;
    final nextWidth = (image.width * .8).round().clamp(1, image.width).toInt();
    final nextHeight = (image.height * .8).round().clamp(1, image.height).toInt();
    image = img.copyResize(image, width: nextWidth, height: nextHeight, interpolation: img.Interpolation.average);
  }
  throw StateError('Image could not be optimized to 300 KB. Please select a smaller image.');
}
