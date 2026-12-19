import 'package:flutter/services.dart';

Future<dynamic> invokePlatform(
  String channel,
  String method,
  dynamic arguments,
) => MethodChannel(channel).invokeMethod<dynamic>(method, arguments);
