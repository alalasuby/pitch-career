import 'dart:convert';
import 'dart:io';

const previewSaveChannel = 'PitchCareerSave';

const previewSaveKeys = {
  'pitch-career.save.v1',
  'pitch-career.settings.v1',
  'pitch-career.talent-unlocks.v1',
  'pitch-career.at-title',
};

(String, String)? parsePreviewSaveMessage(String message) {
  final Object? data;
  try {
    data = jsonDecode(message);
  } on FormatException {
    return null;
  }
  if (data is! List<Object?> || data.length != 2) return null;
  final [key, value] = data;
  if (key is! String || value is! String || !previewSaveKeys.contains(key)) {
    return null;
  }
  return (key, value);
}

class PreviewSaveStore {
  PreviewSaveStore(Directory appSupport)
    : _directory = Directory(
        '${appSupport.path}${Platform.pathSeparator}pitch-career-html-saves',
      );

  final Directory _directory;

  File _file(String key) =>
      File('${_directory.path}${Platform.pathSeparator}$key');

  Future<Map<String, String>> read() async {
    final values = <String, String>{};
    await _directory.create(recursive: true);
    for (final key in previewSaveKeys) {
      final file = _file(key);
      if (await file.exists()) values[key] = await file.readAsString();
    }
    return values;
  }

  Future<void> write(String key, String value) async {
    if (!previewSaveKeys.contains(key)) throw ArgumentError('Unknown save slot');
    final file = _file(key);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(value, flush: true);
    await temporary.rename(file.path);
  }
}
