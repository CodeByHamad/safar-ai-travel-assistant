import 'dart:io';

import 'package:flutter/painting.dart';

ImageProvider localPhotoImage(String source) => FileImage(File(source));
