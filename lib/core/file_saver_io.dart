import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Returns a short message for the user
Future<String> saveAndOpen(Uint8List bytes, String filename, {String mime = 'application/pdf'}) async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory('${dir.path}${Platform.pathSeparator}bills');
  if (!await folder.exists()) await folder.create(recursive: true);
  final file = File('${folder.path}${Platform.pathSeparator}$filename');
  await file.writeAsBytes(bytes, flush: true);
  final r = await OpenFilex.open(file.path, type: mime);
  return r.type == ResultType.done ? 'Opened $filename' : 'Saved $filename (no PDF viewer found)';
}
