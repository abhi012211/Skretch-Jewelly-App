import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:image/image.dart' as img;
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../services/api_service.dart';

class ColoringScreen extends StatefulWidget {
  final int sketchId;
  final String processedUrl;

  const ColoringScreen({
    super.key,
    required this.sketchId,
    required this.processedUrl,
  });

  @override
  State<ColoringScreen> createState() => _ColoringScreenState();
}

class _ColoringScreenState extends State<ColoringScreen> {
  img.Image? _image;
  Uint8List? _displayBytes;
  bool _isLoading = true;
  Color _selectedColor = Colors.red;
  final List<img.Image> _history = [];

  final List<Color> _palette = [
    Colors.red,
    Colors.green,
    Colors.blue,
    Colors.yellow,
    Colors.orange,
    Colors.purple,
    Colors.pink,
    Colors.cyan,
    Colors.brown,
    Colors.black,
    Colors.white,
  ];

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final api = context.read<ApiService>();
      final url = api.getImageUrl(widget.processedUrl);
      debugPrint('ColoringScreen: Loading image from $url');

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final bytes = response.bodyBytes;
        final decoded = img.decodeImage(bytes);

        if (decoded != null) {
          // Backend now resizes to 800px, so we use it directly
          if (mounted) {
            setState(() {
              _image = decoded;
              _displayBytes = img.encodePng(decoded); // Or Bmp for speed
              _isLoading = false;
            });
          }
        } else {
          throw Exception('Failed to decode image data');
        }
      } else {
        throw Exception('Failed to load image: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error loading image: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading image: $e')));
      }
    }
  }

  void _handleTap(TapUpDetails details, BoxConstraints constraints) {
    if (_image == null || _isLoading) return;

    final localPos = details.localPosition;

    // Maintain aspect ratio logic (BoxFit.contain)
    double displayedWidth = constraints.maxWidth;
    double displayedHeight = constraints.maxHeight;
    double imageAspectRatio = _image!.width / _image!.height;
    double screenAspectRatio = constraints.maxWidth / constraints.maxHeight;

    double offsetX = 0;
    double offsetY = 0;
    double scale = 1.0;

    if (screenAspectRatio > imageAspectRatio) {
      // Screen is wider than image (fit height)
      scale = constraints.maxHeight / _image!.height;
      displayedWidth = _image!.width * scale;
      offsetX = (constraints.maxWidth - displayedWidth) / 2;
    } else {
      // Screen is taller than image (fit width)
      scale = constraints.maxWidth / _image!.width;
      displayedHeight = _image!.height * scale;
      offsetY = (constraints.maxHeight - displayedHeight) / 2;
    }

    // Map touch to image coords
    int x = ((localPos.dx - offsetX) / scale).round();
    int y = ((localPos.dy - offsetY) / scale).round();

    debugPrint(
      'Tap: localPos=$localPos, offset=($offsetX, $offsetY), scale=$scale',
    );
    debugPrint(
      'Mapped coords: ($x, $y), Image size: ${_image!.width}x${_image!.height}',
    );

    if (x >= 0 && x < _image!.width && y >= 0 && y < _image!.height) {
      _floodFill(x, y, _selectedColor);
    }
  }

  bool _isColorSimilar(
    num r1,
    num g1,
    num b1,
    num r2,
    num g2,
    num b2,
    int tolerance,
  ) {
    final rDiff = (r1 - r2).abs();
    final gDiff = (g1 - g2).abs();
    final bDiff = (b1 - b2).abs();
    return (rDiff + gDiff + bDiff) <= tolerance;
  }

  void _saveToHistory() {
    if (_image != null) {
      if (_history.length >= 10) {
        _history.removeAt(0); // Limit history size
      }
      _history.add(_image!.clone());
    }
  }

  void _undo() {
    if (_history.isNotEmpty) {
      setState(() {
        _image = _history.removeLast();
        _displayBytes = img.encodePng(_image!); // Re-encode to display
      });
    }
  }

  Future<void> _floodFill(int x, int y, Color color) async {
    if (_image == null) return;

    debugPrint('Starting flood fill at ($x, $y) with color $color');

    // Convert generic Color to img.Color
    final targetColor = img.ColorRgba8(
      (color.r * 255).round(),
      (color.g * 255).round(),
      (color.b * 255).round(),
      255,
    );

    // Get starting color
    final startPixel = _image!.getPixel(x, y);
    final startR = startPixel.r;
    final startG = startPixel.g;
    final startB = startPixel.b;

    debugPrint('Start pixel color: R=$startR, G=$startG, B=$startB');
    debugPrint(
      'Target color: R=${targetColor.r}, G=${targetColor.g}, B=${targetColor.b}',
    );

    // Don't fill if color is similar to target already
    if (_isColorSimilar(
      startR,
      startG,
      startB,
      targetColor.r,
      targetColor.g,
      targetColor.b,
      10,
    )) {
      debugPrint('Start color is too similar to target. Aborting.');
      return;
    }

    // Run generic Queue-based flood fill
    // This blocks UI, so in prod use compute()

    _saveToHistory(); // Save state before modifying

    final int width = _image!.width;
    final int height = _image!.height;
    final Queue<img.Point> queue = Queue();
    queue.add(img.Point(x, y));

    // To safe guard
    int iterations = 0;
    // Tolerance for matching matching start color (handle compression artifacts)
    const int fillTolerance = 50;

    int pixelsChanged = 0;

    while (queue.isNotEmpty) {
      final point = queue.removeFirst();
      final px = point.x.toInt();
      final py = point.y.toInt();

      if (px < 0 || px >= width || py < 0 || py >= height) continue;

      final currentPixel = _image!.getPixel(px, py);

      // Check if pixel matches start color within tolerance
      if (_isColorSimilar(
        currentPixel.r,
        currentPixel.g,
        currentPixel.b,
        startR,
        startG,
        startB,
        fillTolerance,
      )) {
        // Also check we aren't re-filling same color to avoid loops
        if (!_isColorSimilar(
          currentPixel.r,
          currentPixel.g,
          currentPixel.b,
          targetColor.r,
          targetColor.g,
          targetColor.b,
          0,
        )) {
          _image!.setPixel(px, py, targetColor);
          pixelsChanged++;

          queue.add(img.Point(px + 1, py));
          queue.add(img.Point(px - 1, py));
          queue.add(img.Point(px, py + 1));
          queue.add(img.Point(px, py - 1));

          iterations++;
          // Limit to prevent infinite loops in bad cases (increased limit)
          if (iterations > width * height) {
            debugPrint('Hit iteration limit!');
            break;
          }
        }
      }
    }

    debugPrint('Flood fill complete. Changed $pixelsChanged pixels.');

    setState(() {
      _displayBytes = img.encodePng(_image!);
    });
  }

  void _openColorPicker() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Pick a color'),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: _selectedColor,
              onColorChanged: (color) {
                setState(() => _selectedColor = color);
              },
              pickerAreaHeightPercent: 0.8,
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Done'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveWork() async {
    if (_image == null) return;

    setState(() => _isLoading = true);

    try {
      // 1. Encode image to PNG
      final pngBytes = img.encodePng(_image!);

      // 2. Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final tempFile = File(
        '${tempDir.path}/colored_work_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await tempFile.writeAsBytes(pngBytes);

      // 3. Upload to backend
      final api = context.read<ApiService>();
      await api.saveWork(widget.sketchId, tempFile);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Work saved successfully!')),
        );
      }
    } catch (e) {
      debugPrint('Error saving work: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save work: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Coloring Canvas'),
        actions: [
          IconButton(
            onPressed: _history.isNotEmpty ? _undo : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(onPressed: _saveWork, icon: const Icon(Icons.save)),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: _isLoading
                  ? const CircularProgressIndicator()
                  : _displayBytes != null
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          onTapUp: (details) =>
                              _handleTap(details, constraints),
                          child: Image.memory(
                            _displayBytes!,
                            fit: BoxFit.contain,
                            width: constraints.maxWidth,
                            height: constraints.maxHeight,
                          ),
                        );
                      },
                    )
                  : const Center(
                      child: Text(
                        'Failed to load image',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
            ),
          ),
          SizedBox(
            height: 80,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _palette.length + 1,
              itemBuilder: (context, index) {
                if (index == _palette.length) {
                  return GestureDetector(
                    onTap: _openColorPicker,
                    child: Container(
                      margin: const EdgeInsets.all(8),
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey, width: 2),
                      ),
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Colors.red, Colors.green, Colors.blue],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: const Icon(Icons.add, color: Colors.white),
                      ),
                    ),
                  );
                }

                final color = _palette[index];
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = color),
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: _selectedColor == color
                          ? Border.all(color: Colors.black, width: 3)
                          : null,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
