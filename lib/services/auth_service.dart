import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AppUser {
  final String uid;
  final String? mobile;
  final String? gender;
  final String? state;

  AppUser({required this.uid, this.mobile, this.gender, this.state});
}

final authServiceProvider = StateNotifierProvider<AuthService, AppUser?>((ref) {
  return AuthService();
});

class AuthService extends StateNotifier<AppUser?> {
  AuthService() : super(null) {
    _init();
  }

  final String _baseUrl = 'http://10.0.2.2:5005';

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('user_id');
    final mobile = prefs.getString('user_mobile');
    final gender = prefs.getString('user_gender');
    
    if (id != null) {
      state = AppUser(uid: id, mobile: mobile, gender: gender);
    }
  }

  Future<Map<String, dynamic>?> signInWithCustomBackend(String loginid, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'loginid': loginid, 'password': password}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final userData = data['user'];
        
        final user = AppUser(
          uid: userData['id'].toString(),
          mobile: userData['mobile']?.toString(),
          gender: userData['gender']?.toString(),
          state: userData['state']?.toString(),
        );
        
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', data['token']);
        await prefs.setString('user_id', user.uid);
        await prefs.setString('user_mobile', user.mobile ?? '');
        await prefs.setString('user_gender', user.gender ?? '');
        
        state = user;
        return data;
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['error'] ?? 'Login failed');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    state = null;
  }
}
