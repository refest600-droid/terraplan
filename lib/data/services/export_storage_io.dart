import 'dart:io';
import 'package:path_provider/path_provider.dart';

class SavedExportFile {
  const SavedExportFile({
    required this.name,
    required this.path,
    required this.isGpx,
    required this.modifiedAt,
    required this.sizeBytes,
  });

  final String name;
  final String path;
  final bool isGpx;
  final DateTime modifiedAt;
  final int sizeBytes;
}

Future<Directory> _getExportsDirectory() async {
  final base = await getApplicationDocumentsDirectory();
  final dir = Directory('${base.path}/terraplan_exports');
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
}

Future<String> saveExportFileImpl({
  required String fileName,
  required String content,
}) async {
  final dir = await _getExportsDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsString(content);
  return file.path;
}

Future<List<SavedExportFile>> listExportFilesImpl() async {
  try {
    final dir = await _getExportsDirectory();
    final files = await dir.list().toList();
    final results = <SavedExportFile>[];
    for (final entity in files) {
      if (entity is! File) continue;
      final lower = entity.path.toLowerCase();
      if (!lower.endsWith('.json') && !lower.endsWith('.gpx')) continue;
      final stat = await entity.stat();
      final name = entity.path.split(Platform.pathSeparator).last;
      results.add(
        SavedExportFile(
          name: name,
          path: entity.path,
          isGpx: lower.endsWith('.gpx'),
          modifiedAt: stat.modified,
          sizeBytes: stat.size,
        ),
      );
    }
    results.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return results;
  } catch (_) {
    return const [];
  }
}

Future<String> readExportFileImpl(String path) => File(path).readAsString();
