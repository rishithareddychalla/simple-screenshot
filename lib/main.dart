// main.dart
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const ScreenshotApp());
}

class ScreenshotApp extends StatelessWidget {
  const ScreenshotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simple Screenshot App',
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScreenshotController _fullScreenController = ScreenshotController();
  final ScreenshotController _widgetController = ScreenshotController();
  List<File> _savedFiles = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadSavedImages();
  }

  Future<Directory> _appImagesDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory('${dir.path}/screenshots');
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  Future<void> _loadSavedImages() async {
    final dir = await _appImagesDir();
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => _isImageFile(f.path))
            .toList()
          ..sort(
            (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
          );
    setState(() {
      _savedFiles = files;
    });
  }

  bool _isImageFile(String path) {
    final ext = path.toLowerCase();
    return ext.endsWith('.png') ||
        ext.endsWith('.jpg') ||
        ext.endsWith('.jpeg');
  }

  Future<bool> _requestPermissions() async {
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

  Future<void> _captureAndSave({
    required ScreenshotController controller,
    bool saveToGallery = true,
  }) async {
    setState(() => _loading = true);
    try {
      final allowed = await _requestPermissions();
      if (!allowed) {
        setState(() => _loading = false);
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
        setState(() => _loading = false);
        return;
      }

      final name = await _askFileName();
      if (name == null) {
        setState(() => _loading = false);
        return;
      }

      final dir = await _appImagesDir();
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

      await _loadSavedImages();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Screenshot saved.')));
    } catch (e, st) {
      debugPrint('Error saving screenshot: $e\n$st');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to save: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<String?> _askFileName() async {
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

  Future<void> _shareFile(File file) async {
    await Share.shareXFiles([XFile(file.path)], text: 'Sharing screenshot');
  }

  Future<void> _deleteFile(File file) async {
    if (await file.exists()) {
      await file.delete();
      await _loadSavedImages();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Wrap entire scaffold in Screenshot to capture full screen
    return Screenshot(
      controller: _fullScreenController,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Simple Screenshot App'),
          actions: [
            IconButton(
              icon: const Icon(Icons.photo_library),
              tooltip: 'Gallery',
              onPressed: () async {
                await _loadSavedImages();
                if (!mounted) return;
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => GalleryScreen(
                      files: _savedFiles,
                      onRefresh: _loadSavedImages,
                      onShare: _shareFile,
                      onDelete: _deleteFile,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        floatingActionButton: _loading
            ? const FloatingActionButton(
                onPressed: null,
                child: CircularProgressIndicator(color: Colors.white),
              )
            : FloatingActionButton.extended(
                icon: const Icon(Icons.camera_alt),
                label: const Text('Capture Full Screen'),
                onPressed: () =>
                    _captureAndSave(controller: _fullScreenController),
              ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Example UI (this is what will be captured if you tap "Capture Full Screen")',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                // This is the widget we can capture separately
                Screenshot(
                  controller: _widgetController,
                  child: Card(
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: const [
                              CircleAvatar(child: Icon(Icons.person)),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Profile Card — capture this widget separately',
                                  style: TextStyle(fontSize: 16),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'This card demonstrates capturing a specific widget/area. You can press the button below to capture only this card.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _captureAndSave(
                              controller: _widgetController,
                              saveToGallery: true,
                            ),
                            icon: const Icon(Icons.crop_square),
                            label: const Text('Capture This Widget'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Demo content below (scroll and capture full screen including these items).',
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < 6; i++) _demoTile(i),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () async {
                    // Force reload gallery list
                    await _loadSavedImages();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Gallery reloaded')),
                    );
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reload saved screenshots'),
                ),
                const SizedBox(height: 60),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _demoTile(int index) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text('${index + 1}')),
        title: Text('Demo item ${index + 1}'),
        subtitle: const Text(
          'Example description text to show scrollable content.',
        ),
      ),
    );
  }
}

class GalleryScreen extends StatefulWidget {
  final List<File> files;
  final Future<void> Function() onRefresh;
  final Future<void> Function(File) onShare;
  final Future<void> Function(File) onDelete;

  const GalleryScreen({
    super.key,
    required this.files,
    required this.onRefresh,
    required this.onShare,
    required this.onDelete,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late List<File> files;

  @override
  void initState() {
    super.initState();
    files = widget.files;
  }

  Future<void> _openPreview(File file) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PreviewScreen(
          file: file,
          onDelete: widget.onDelete,
          onShare: widget.onShare,
        ),
      ),
    );
    await widget.onRefresh();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Screenshots'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await widget.onRefresh();
              final dir = await getApplicationDocumentsDirectory();
              final imagesDir = Directory('${dir.path}/screenshots');
              final updated =
                  imagesDir
                      .listSync()
                      .whereType<File>()
                      .where((f) => f.path.toLowerCase().endsWith('.png'))
                      .toList()
                    ..sort(
                      (a, b) => b.statSync().modified.compareTo(
                        a.statSync().modified,
                      ),
                    );
              setState(() {
                files = updated;
              });
            },
          ),
        ],
      ),
      body: files.isEmpty
          ? const Center(child: Text('No screenshots saved yet'))
          : GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: files.length,
              itemBuilder: (context, idx) {
                final f = files[idx];
                return GestureDetector(
                  onTap: () => _openPreview(f),
                  child: Hero(
                    tag: f.path,
                    child: Image.file(f, fit: BoxFit.cover),
                  ),
                );
              },
            ),
    );
  }
}

class PreviewScreen extends StatelessWidget {
  final File file;
  final Future<void> Function(File) onDelete;
  final Future<void> Function(File) onShare;

  const PreviewScreen({
    super.key,
    required this.file,
    required this.onDelete,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Preview'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () async {
              await onShare(file);
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete'),
                  content: const Text('Delete this screenshot?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(c).pop(false),
                      child: const Text('No'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.of(c).pop(true),
                      child: const Text('Yes'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await onDelete(file);
                if (context.mounted) Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Hero(tag: file.path, child: Image.file(file)),
      ),
    );
  }
}
