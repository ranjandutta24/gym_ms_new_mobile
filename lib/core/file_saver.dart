// Save + open a downloaded file (bill PDFs).
// Phones/desktop: write to the app's documents folder and open with the system viewer.
// Web: trigger a browser download.
export 'file_saver_io.dart' if (dart.library.js_interop) 'file_saver_web.dart';
