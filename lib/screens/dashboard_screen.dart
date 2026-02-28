import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import 'coloring_screen.dart';
import '../parametric_generation_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<dynamic> _sketches = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSketches();
  }

  Future<void> _loadSketches() async {
    try {
      final sketches = await context.read<ApiService>().getSketches();
      setState(() {
        _sketches = sketches;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile != null) {
      _uploadSketch(File(pickedFile.path));
    }
  }

  Future<void> _uploadSketch(File file) async {
    setState(() => _isLoading = true);
    try {
      final result = await context.read<ApiService>().uploadSketch(file);
      // Backend returns: { message, sketchId, processedUrl }
      // Navigate to Coloring Screen with this info
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ColoringScreen(
              sketchId: result['sketchId'],
              processedUrl: result['processedUrl'],
            ),
          ),
        ).then((_) => _loadSketches()); // Reload when returning
      }
    } catch (e, stackTrace) {
      print('DashboardScreen: Error uploading sketch: $e');
      print('DashboardScreen: Stack trace: $stackTrace');
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _logout() async {
    await context.read<ApiService>().logout();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }

  Future<void> _deleteSketch(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Sketch?'),
        content: const Text(
          'This will permanently delete this sketch and all its colorings. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await context.read<ApiService>().deleteSketch(id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sketch deleted successfully')),
          );
          _loadSketches();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Gallery'),
        actions: [
          IconButton(onPressed: _loadSketches, icon: const Icon(Icons.refresh)),
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _sketches.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.image_not_supported, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    "No sketches yet. Upload one!",
                    style: TextStyle(color: Colors.grey, fontSize: 18),
                  ),
                ],
              ),
            )
          : GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
              ),
              itemCount: _sketches.length,
              itemBuilder: (context, index) {
                final sketch = _sketches[index];
                // Prefer colored image if available
                final url =
                    sketch['colored_path'] ??
                    sketch['processed_path'] ??
                    sketch['original_path'];
                return Stack(
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ColoringScreen(
                              sketchId: sketch['id'],
                              processedUrl:
                                  sketch['colored_path'] ??
                                  sketch['processed_path'],
                            ),
                          ),
                        ).then((_) => _loadSketches());
                      },
                      child: Card(
                        child: SizedBox.expand(
                          child: Image.network(
                            api.getImageUrl(url),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.white.withOpacity(0.9),
                            radius: 16,
                            child: IconButton(
                              iconSize: 18,
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.view_in_ar,
                                color: Colors.blue,
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        ParametricGenerationScreen(
                                          imageUrl: api.getImageUrl(url),
                                        ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          CircleAvatar(
                            backgroundColor: Colors.white.withOpacity(0.9),
                            radius: 16,
                            child: IconButton(
                              iconSize: 18,
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deleteSketch(sketch['id']),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'cam',
            onPressed: () => _pickImage(ImageSource.camera),
            child: const Icon(Icons.camera_alt),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'gal',
            onPressed: () => _pickImage(ImageSource.gallery),
            child: const Icon(Icons.photo_library),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}
