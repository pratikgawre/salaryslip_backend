import 'dart:io';
import 'dart:typed_data';

import 'package:printing/printing.dart';

Future<bool> savePdfBytes({
  required Uint8List bytes,
  required String fileName,
}) async {
  if (!Platform.isWindows) {
    return Printing.layoutPdf(name: fileName, onLayout: (_) async => bytes);
  }

  final path = await _pickWindowsSavePath(fileName);
  if (path == null) return false;

  await File(path).writeAsBytes(bytes, flush: true);
  return true;
}

Future<String?> _pickWindowsSavePath(String fileName) async {
  final safeFileName = fileName.replaceAll("'", "''");
  final script =
      """
Add-Type -AssemblyName System.Windows.Forms
\$dialog = New-Object System.Windows.Forms.SaveFileDialog
\$dialog.Filter = 'PDF Document (*.pdf)|*.pdf'
\$dialog.FileName = '$safeFileName'
\$dialog.DefaultExt = 'pdf'
\$dialog.AddExtension = \$true
\$dialog.OverwritePrompt = \$true
if (\$dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
  Write-Output \$dialog.FileName
}
""";

  final result = await Process.run('powershell.exe', [
    '-NoProfile',
    '-STA',
    '-ExecutionPolicy',
    'Bypass',
    '-Command',
    script,
  ]);

  if (result.exitCode != 0) return null;

  final path = result.stdout.toString().trim();
  return path.isEmpty ? null : path;
}
