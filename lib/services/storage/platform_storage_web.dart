import 'dart:html' show window;

class PlatformStorageBase {
  Future<String?> read(String key) async {
    return window.localStorage[key];
  }

  Future<void> write(String key, String value) async {
    window.localStorage[key] = value;
  }
}
