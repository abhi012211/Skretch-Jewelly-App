import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // Use 10.0.2.2 for Android emulator to access localhost
  // Use localhost for iOS simulator
  static String get baseUrl {
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:3333/api';
    }
    return 'http://localhost:3333/api';
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('userId');
  }

  Future<dynamic> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', data['token']);
      await prefs.setInt('userId', data['user']['id']);
      return data;
    } else {
      throw Exception(jsonDecode(response.body)['message']);
    }
  }

  Future<dynamic> register(
    String username,
    String email,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'email': email,
        'password': password,
      }),
    );

    if (response.statusCode == 201) {
      return jsonDecode(response.body);
    } else {
      throw Exception(jsonDecode(response.body)['message']);
    }
  }

  Future<dynamic> uploadSketch(File imageFile) async {
    final url = Uri.parse('$baseUrl/images/upload');
    print('ApiService: Uploading sketch to $url');
    print('ApiService: File path: ${imageFile.path}');

    final request = http.MultipartRequest('POST', url);
    final token = await getToken();
    request.headers['Authorization'] = 'Bearer $token';

    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    print('ApiService: Response status: ${response.statusCode}');
    print('ApiService: Response body: ${response.body}');

    if (response.statusCode == 201) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to upload sketch: ${response.body}');
    }
  }

  Future<dynamic> saveWork(int sketchId, File imageFile) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/images/save'),
    );
    final token = await getToken();
    request.headers['Authorization'] = 'Bearer $token';
    request.fields['sketchId'] = sketchId.toString();

    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 201) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to save work');
    }
  }

  Future<List<dynamic>> getSketches() async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/images/my-sketches'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load sketches');
    }
  }

  String getImageUrl(String relativePath) {
    // Correctly format the URL
    // relativePath comes as "processed/filename.png" or "uploads/filename.png"
    // server.js serves static files at /processed and /uploads
    // But server might return "processed\filename.png" on windows, need to fix slashes
    var fixedPath = relativePath.replaceAll('\\', '/');
    if (fixedPath.startsWith('/')) {
      fixedPath = fixedPath.substring(1);
    }
    // Use correct host based on platform
    final host = Platform.isAndroid ? '10.0.2.2' : 'localhost';
    return 'http://$host:3333/$fixedPath';
  }

  Future<void> deleteSketch(int id) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/images/$id'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to delete sketch');
    }
  }
}
