import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'preview_screen.dart';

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
