import '../platform/local_image.dart';

import 'package:flutter/material.dart';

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
  final double? width;
  final double? height;
  final BoxFit fit;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(source);
    final ImageProvider image;
    if (uri != null &&
        uri.host.isNotEmpty &&
        (uri.scheme == 'https' || uri.scheme == 'http')) {
      image = NetworkImage(source);
    } else if (source.startsWith('/') || source.startsWith('data:image/')) {
      image = localPhotoImage(source);
    } else {
      image = AssetImage(
        source.startsWith('assets/') ? source : 'assets/images/$source.jpg',
      );
    }
    return Image(
      image: image,
      width: width,
      height: height,
      fit: fit,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) => SizedBox(
        width: width,
        height: height,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }
}
