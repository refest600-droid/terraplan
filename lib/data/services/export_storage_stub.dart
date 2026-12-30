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

Future<String> saveExportFileImpl({
  required String fileName,
  required String content,
}) async {
  throw UnsupportedError(
    'Saving export files directly to disk is supported on Android and iOS. Use Copy instead on web.',
  );
}

Future<List<SavedExportFile>> listExportFilesImpl() async => const [];

Future<String> readExportFileImpl(String path) async {
  throw UnsupportedError('Reading local export files is not supported on web.');
}
