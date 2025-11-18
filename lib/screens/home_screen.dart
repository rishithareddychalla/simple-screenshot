import 'dart:io';
import 'package:flutter/material.dart';
import 'package:screenshot/screenshot.dart';
import 'package:screenshot_app/screens/gallery_screen.dart';
import 'package:screenshot_app/utils/screenshot_utils.dart';
import 'package:screenshot_app/widgets/demo_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScreenshotController _fullScreenController = ScreenshotController();
  final ScreenshotController _widgetController = ScreenshotController();
  final ScreenshotController _scrollController = ScreenshotController();
  List<File> _savedFiles = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    final files = await loadSavedImages();
    setState(() {
      _savedFiles = files;
    });
  }

  void _captureAndSaveWrapper({
    required ScreenshotController controller,
    bool saveToGallery = true,
  }) async {
    setState(() => _loading = true);
    await captureAndSave(
      context: context,
      controller: controller,
      saveToGallery: saveToGallery,
    );
    await _loadImages();
    setState(() => _loading = false);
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
                await _loadImages();
                if (!mounted) return;
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => GalleryScreen(
                      files: _savedFiles,
                      onRefresh: _loadImages,
                      onShare: shareFile,
                      onDelete: deleteFile,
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
            : Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FloatingActionButton.extended(
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Full Screen'),
                    onPressed: () =>
                        _captureAndSaveWrapper(controller: _fullScreenController),
                  ),
                  const SizedBox(width: 8),
                  FloatingActionButton.extended(
                    icon: const Icon(Icons.unfold_more),
                    label: const Text('Capture Scrolling'),
                    onPressed: () =>
                        _captureAndSaveWrapper(controller: _scrollController),
                  ),
                ],
              ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Screenshot(
              controller: _scrollController,
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                              onPressed: () => _captureAndSaveWrapper(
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
                  for (var i = 0; i < 6; i++) demoTile(i),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () async {
                      // Force reload gallery list
                      await _loadImages();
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
      ),
    );
  }
}
