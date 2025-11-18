import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

Future<Directory> appImagesDir() async {
  final dir = await getApplicationDocumentsDirectory();
  final imagesDir = Directory('${dir.path}/screenshots');
  if (!await imagesDir.exists()) {
    await imagesDir.create(recursive: true);
  }
  return imagesDir;
}

Future<List<File>> loadSavedImages() async {
  final dir = await appImagesDir();
  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => isImageFile(f.path))
          .toList()
        ..sort(
          (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
        );
  return files;
}

bool isImageFile(String path) {
  final ext = path.toLowerCase();
  return ext.endsWith('.png') ||
      ext.endsWith('.jpg') ||
      ext.endsWith('.jpeg');
}

Future<bool> requestPermissions() async {
  if (Platform.isAndroid) {
    // For Android, request storage or media permissions
    if (await Permission.storage.isGranted) return true;

    final status = await Permission.storage.request();
    // Android 13+ uses READ_MEDIA_IMAGES - permission_handler maps some
    if (status.isGranted) return true;
    return false;
  } else if (Platform.isIOS) {
    final status = await Permission.photos.request();
    return status.isGranted;
  } else {
    return true;
  }
}

Future<void> captureAndSave({
  required BuildContext context,
  required ScreenshotController controller,
  bool saveToGallery = true,
}) async {
  try {
    final allowed = await requestPermissions();
    if (!allowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permission denied. Cannot save image.'),
        ),
      );
      return;
    }

    final Uint8List? image = await controller.capture(
      delay: const Duration(milliseconds: 10),
      pixelRatio: 1.5,
    );

    if (image == null) {
      return;
    }

    final name = await askFileName(context);
    if (name == null) {
      return;
    }

    final dir = await appImagesDir();
    final file = File('${dir.path}/$name.png');
    await file.writeAsBytes(image);

    if (saveToGallery) {
      // Save to gallery using gal package
      try {
        await Gal.putImageBytes(image, name: name);
      } catch (e) {
        debugPrint('Failed to save to gallery: $e');
        // Continue even if gallery save fails - we still saved to app directory
      }
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Screenshot saved.')));
  } catch (e, st) {
    debugPrint('Error saving screenshot: $e\n$st');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Failed to save: $e')));
  }
}

Future<String?> askFileName(BuildContext context) async {
  final defaultName = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
  final controller = TextEditingController(text: defaultName);
  return showDialog<String>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Save screenshot as'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'File name (without extension)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      );
    },
  );
}

Future<void> shareFile(File file) async {
  await Share.shareXFiles([XFile(file.path)], text: 'Sharing screenshot');
}

Future<void> deleteFile(File file) async {
  if (await file.exists()) {
    await file.delete();
  }
}
