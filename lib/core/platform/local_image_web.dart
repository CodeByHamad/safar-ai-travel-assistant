import 'package:flutter/painting.dart';

ImageProvider localPhotoImage(String source) => source.startsWith('data:image/')
    ? MemoryImage(UriData.parse(source).contentAsBytes())
    : NetworkImage(source);
