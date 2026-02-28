import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:model_viewer_plus/model_viewer_plus.dart';

class ParametricGenerationScreen extends StatefulWidget {
  final String imageUrl;

  const ParametricGenerationScreen({Key? key, required this.imageUrl})
    : super(key: key);

  @override
  _ParametricGenerationScreenState createState() =>
      _ParametricGenerationScreenState();
}

class _ParametricGenerationScreenState
    extends State<ParametricGenerationScreen> {
  bool _isLoading = false;
  String? _modelUrl;
  Map<String, dynamic>? _extractedParams;
  String? _errorMsg;

  Future<void> _generate3DModel() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      // NOTE: Update this IP to your machine's IP if testing on a real physical device
      final response = await http.post(
        Uri.parse('http://localhost:3333/api/generation/parametric-ring'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'imageUrl': widget.imageUrl}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _modelUrl = 'http://localhost:3333' + data['modelUrl'];
          _extractedParams = data['extractedParams'];
        });
      } else {
        setState(() {
          _errorMsg =
              'Failed to generate model. Server returned: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _errorMsg = 'Network Error: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('3D Ring Generation')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_modelUrl != null)
                Expanded(
                  child: Column(
                    children: [
                      const Text(
                        'Success! Model Generated.',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text('Parameters used:\n$_extractedParams'),
                      const SizedBox(height: 10),
                      Text(
                        'Download Model at:\n$_modelUrl',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          child: ModelViewer(
                            src: _modelUrl!,
                            alt: "Generated 3D ring",
                            autoRotate: true,
                            cameraControls: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_isLoading)
                const Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'AI is extracting dimensions and FreeCAD is generating...\n(This can take ~10-15 seconds)',
                    ),
                  ],
                )
              else if (_errorMsg != null)
                Text(_errorMsg!, style: const TextStyle(color: Colors.red))
              else
                const Text('Ready to convert your sketch to 3D!'),

              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _generate3DModel,
                child: const Text('Generate 3D Model'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
