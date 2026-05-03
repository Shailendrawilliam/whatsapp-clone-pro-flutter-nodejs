import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService();
});

class StorageService {
  static const String _hostingerUploadUrl = 'https://dodgio.in/upload.php';

  Future<String?> uploadFile({required String path, required File file}) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_hostingerUploadUrl));
      
      // Attach the file
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          file.path,
        ),
      );

      // You can send additional fields if needed, like the path
      request.fields['path'] = path;

      final response = await request.send();

      if (response.statusCode == 200) {
        final responseData = await response.stream.bytesToString();
        // Assuming your PHP script returns the plain URL on success
        if (responseData.startsWith('http')) {
          return responseData.trim();
        } else {
          print('Server error: $responseData');
          return null;
        }
      } else {
        print('HTTP Error: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Error uploading file to Hostinger: $e');
      return null;
    }
  }
}
