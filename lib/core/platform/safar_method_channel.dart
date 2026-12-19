import 'platform_native.dart'
    if (dart.library.js_interop) 'platform_web.dart'
    as platform;

/// Keeps Android's existing channels and supplies browser equivalents on web.
class SafarMethodChannel {
  const SafarMethodChannel(this.name);
  final String name;

  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) async =>
      await platform.invokePlatform(name, method, arguments) as T?;
}
