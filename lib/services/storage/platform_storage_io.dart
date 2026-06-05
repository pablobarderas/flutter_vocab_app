import 'dart:convert';
import 'dart:io';

class PlatformStorageBase {
  String _filePath() {
    final dir = Directory.systemTemp;
    return '${dir.path}/vocab_app_data.json';
  }

  Future<String?> read(String key) async {
    try {
      final file = File(_filePath());
      if (await file.exists()) {
        final json = await file.readAsString();
        final data = jsonDecode(json) as Map<String, dynamic>;
        return data[key] as String?;
      }
    } catch (_) {}
    return null;
  }

  Future<void> write(String key, String value) async {
    try {
      final file = File(_filePath());
      Map<String, dynamic> data = {};
      if (await file.exists()) {
        final existing = await file.readAsString();
        data = jsonDecode(existing) as Map<String, dynamic>;
      }
      data[key] = value;
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(data));
    } catch (_) {}
  }
}
