import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class ExamCsvFile {
  final String name;
  final Uint8List bytes;

  const ExamCsvFile({
    required this.name,
    required this.bytes,
  });
}

class ExamCsvFilePicker {
  const ExamCsvFilePicker();

  Future<ExamCsvFile?> pickCsv() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );

    if (result == null) {
      return null;
    }

    final file = result.files.single;

    if (file.bytes == null) {
      throw Exception(
        'Unable to read the selected CSV file.',
      );
    }

    return ExamCsvFile(
      name: file.name,
      bytes: file.bytes!,
    );
  }
}