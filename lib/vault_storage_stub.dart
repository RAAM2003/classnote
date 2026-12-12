import 'dart:io';
import 'package:path_provider/path_provider.dart';

Future<String?> readVault(String filename) async {
  final directory = await getApplicationDocumentsDirectory();
  final file = File('${directory.path}/$filename');
  if (!await file.exists()) return null;
  return file.readAsString();
}

Future<void> writeVault(String filename, String value) async {
  final directory = await getApplicationDocumentsDirectory();
  await File('${directory.path}/$filename').writeAsString(value, flush: true);
}

Future<void> writeDailyReport(String date, String value) async {
  final directory = await getApplicationDocumentsDirectory();
  final reports = Directory('${directory.path}/reports');
  await reports.create(recursive: true);
  await File('${reports.path}/classnote-$date.cnr')
      .writeAsString(value, flush: true);
}
