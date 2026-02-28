import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class SketchTo3DScreen extends StatefulWidget {
  @override
  _SketchTo3DScreenState createState() => _SketchTo3DScreenState();
}

class _SketchTo3DScreenState extends State<SketchTo3DScreen> {
  File? _selectedImage;
  bool _isProcessing = false;
  Map<String, dynamic>? _conversionResult;
  List<Map<String, dynamic>> _availableConversions = [];

  @override
  void initState() {
    super.initState();
    _loadConversions();
  }

  Future<void> _loadConversions() async {
    try {
      final response = await http.get(Uri.parse('http://localhost:5000/api/sketch-to-3d/conversions'));
      if (response.statusCode == 200) {
        final List<dynamic> conversions = json.decode(response.body);
        setState(() {
          _availableConversions = List<Map<String, dynamic>>.from(conversions);
        });
      }
    } catch (e) {
      print('Error loading conversions: $e');
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
        _conversionResult = null;
      });
    }
  }

  Future<void> _convertTo3D() async {
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please select an image first')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('http://localhost:5000/api/sketch-to-3d/convert'),
      );

      request.files.add(
        await http.MultipartFile.fromPath(
          'sketch',
          _selectedImage!.path,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final result = json.decode(response.body);
        setState(() {
          _conversionResult = result;
          _isProcessing = false;
        });

        // Refresh conversions list
        _loadConversions();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Successfully converted to 3D!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception('Conversion failed');
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _downloadFile(String url, String filename) async {
    try {
      final response = await http.get(Uri.parse(url));
      
      if (response.statusCode == 200) {
        final bytes = response.bodyBytes;
        final directory = await getApplicationDocumentsDirectory();
        final file = File('${directory.path}/$filename');
        await file.writeAsBytes(bytes);
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ Downloaded $filename')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Download failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Sketch to 3D Converter'),
        backgroundColor: Colors.deepPurple,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildImagePicker(),
            SizedBox(height: 16),
            _buildConvertButton(),
            SizedBox(height: 16),
            if (_conversionResult != null) _buildResults(),
            SizedBox(height: 16),
            _buildConversionsList(),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePicker() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step 1: Select Sketch',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: _selectedImage != null
                  ? Image.file(
                      _selectedImage!,
                      fit: BoxFit.contain,
                    )
                  : Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.image, size: 48, color: Colors.grey),
                          SizedBox(height: 8),
                          Text(
                            'No image selected',
                            style: TextStyle(color: Colors.grey),
                          ),
                          SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: _pickImage,
                            child: Text('Choose Image'),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConvertButton() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step 2: Convert to 3D',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _convertTo3D,
                icon: _isProcessing 
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(Icons.transform),
                label: Text(_isProcessing ? 'Converting...' : 'Convert to 3D'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  minimumSize: Size(double.infinity, 50),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    final result = _conversionResult!;
    final data = result['data'];

    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '✅ Conversion Results',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
            ),
            SizedBox(height: 16),
            _buildResultItem('Jewelry Type', data['jewelryType']),
            _buildResultItem('Shapes Detected', data['shapesDetected'].toString()),
            _buildResultItem('Original Image', data['originalImage']),
            SizedBox(height: 16),
            Text(
              'Generated Files:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            if (data['generatedFiles'] != null) ...[
              for (final file in data['generatedFiles'].entries)
                ListTile(
                  leading: Icon(Icons.file_download),
                  title: Text(file.value['name']),
                  subtitle: Text(file.value['type']),
                  trailing: IconButton(
                    icon: Icon(Icons.download),
                    onPressed: () => _downloadFile(file.value['url'], file.value['name']),
                  ),
                ),
            ],
            if (data['previewImage'] != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Preview:',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Image.network(
                    data['previewImage'],
                    height: 200,
                    fit: BoxFit.contain,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultItem(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: Colors.deepPurple),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversionsList() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Previous Conversions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            if (_availableConversions.isEmpty)
              Text(
                'No conversions yet',
                style: TextStyle(color: Colors.grey),
              )
            else
              ..._availableConversions.map((conversion) => ListTile(
                leading: Icon(Icons.history),
                title: Text(conversion['id']),
                subtitle: Text('Created: ${conversion['createdAt']}'),
                trailing: Icon(Icons.chevron_right),
                onTap: () {
                  // TODO: Navigate to conversion details
                },
              )),
          ],
        ),
      ),
    );
  }
}
