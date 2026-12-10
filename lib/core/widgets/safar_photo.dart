import 'dart:io';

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
    final ImageProvider image = source.startsWith('/')
        ? FileImage(File(source))
        : AssetImage('assets/images/$source.jpg');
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
