import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Saves [text] as a file: a download on the web, the share sheet elsewhere
/// (so it can go to Files, Drive, email, …).
Future<void> saveTextFile(BuildContext context, String fileName, String text) async {
  final bytes = Uint8List.fromList(utf8.encode(text));
  final file = XFile.fromData(bytes, name: fileName, mimeType: 'application/json');
  if (kIsWeb) {
    await file.saveTo(fileName);
    return;
  }
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(
    ShareParams(
      files: [file],
      fileNameOverrides: [fileName],
      subject: fileName,
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ),
  );
}

/// Lets the user pick a backup file; returns its text, or null if cancelled.
Future<String?> pickTextFile() async {
  const group = XTypeGroup(
    label: 'Backup',
    extensions: ['json'],
    mimeTypes: ['application/json'],
    uniformTypeIdentifiers: ['public.json'],
  );
  final file = await openFile(acceptedTypeGroups: [group]);
  return file?.readAsString();
}
