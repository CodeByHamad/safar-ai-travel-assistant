import '../platform/local_image.dart';

import 'package:flutter/material.dart';

/// Resizes only this app's unsigned ImageKit deliveries; stored URLs are intact.
String displayPhotoSource(String source, int pixelWidth) {
  final uri = Uri.tryParse(source);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'ik.imagekit.io' ||
      !uri.path.startsWith('/safarapp2026/') ||
      uri.path.contains('/tr:') ||
      uri.queryParameters.containsKey('tr') ||
      uri.queryParameters.containsKey('ik-s'))
    return source;
  return uri
      .replace(
        queryParameters: {...uri.queryParameters, 'tr': 'w-$pixelWidth,q-80'},
      )
      .toString();
}

class SafarPhoto extends StatelessWidget {
  const SafarPhoto(
    this.source, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.semanticLabel,
  });
  final String source;
  final double? width, height;
  final BoxFit fit;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final screenWidth = media?.size.width ?? 400;
    final logicalWidth = width?.isFinite == true
        ? width!
        : height?.isFinite == true && height! <= 160
        ? screenWidth / 2
        : screenWidth;
    final desired = (logicalWidth * (media?.devicePixelRatio ?? 1).clamp(1, 2))
        .ceil();
    final pixels = const [
      320,
      480,
      640,
      960,
      1280,
      1600,
      1920,
    ].firstWhere((value) => value >= desired, orElse: () => 1920);
    // Contain is used in zoomable full-photo viewers: retain their originals.
    final resize = fit == BoxFit.cover;
    final displaySource = resize ? displayPhotoSource(source, pixels) : source;
    final uri = Uri.tryParse(displaySource);
    ImageProvider image;
    if (uri != null &&
        uri.host.isNotEmpty &&
        (uri.scheme == 'https' || uri.scheme == 'http')) {
      image = NetworkImage(displaySource);
    } else if (source.startsWith('/') || source.startsWith('data:image/')) {
      image = localPhotoImage(source);
    } else {
      image = AssetImage(
        source.startsWith('assets/') ? source : 'assets/images/$source.jpg',
      );
    }
    if (resize) image = ResizeImage.resizeIfNeeded(pixels, null, image);
    return Image(
      image: image,
      width: width,
      height: height,
      fit: fit,
      gaplessPlayback: true,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) => SizedBox(
        width: width,
        height: height,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }
}
