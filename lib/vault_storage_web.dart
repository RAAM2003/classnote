import 'dart:html' as html;

// Browser storage is origin-scoped and stores only the encrypted vault envelope.
Future<String?> readVault(String filename) async =>
    html.window.localStorage['classnote:$filename'];

Future<void> writeVault(String filename, String value) async {
  html.window.localStorage['classnote:$filename'] = value;
}

Future<void> writeDailyReport(String date, String value) async {
  html.window.localStorage['classnote:report:$date'] = value;
}
