// lib/api/backend_service.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:spam_blocker/api/local_storage_service.dart';

// --- Data Models for API Responses ---

class RegisterResponse {
  final String status;
  final String? token;
  final int? type;
  final String? error;

  RegisterResponse({required this.status, this.token, this.type, this.error});

  factory RegisterResponse.fromJson(Map<String, dynamic> json) {
    // If status is "blocked", backend might not send type, or send type 2
    int? type = json['type'];
    final status = json['status'] ?? '';
    if (status == 'blocked') {
      type = 2; // Treat hard block as type 2
    }
    
    return RegisterResponse(
      status: status,
      token: json['token'],
      type: type, 
      error: json['error'],
    );
  }
}

class SessionResponse {
  final String status;
  final int? type; // Changed to nullable to safe-guard against missing type

  SessionResponse({required this.status, this.type});

  factory SessionResponse.fromJson(Map<String, dynamic> json) {
    int? type = json['type'];
    final status = json['status'] ?? '';
    // If status is "blocked" or "not authorized", force type 2
    if (status == 'blocked' || status == 'not authorized') {
      type = 2; 
    }
    
    return SessionResponse(
      status: status,
      type: type,
    );
  }
}

class Report {
  final String mobileNumber;
  final int status; // 0: Rejected, 1: Pending, 2: Accepted/Blocked

  Report({required this.mobileNumber, required this.status});

  factory Report.fromJson(Map<String, dynamic> json) {
    return Report(
      mobileNumber: json['MNE'], // Corresponds to the backend field
      status: json['stat'],      // Corresponds to the backend field
    );
  }
}

class BackendService {
  // IMPORTANT: Replace this with your actual backend URL
  // Keeping the existing IP as per user configuration
  final String _baseUrl = 'http://10.196.61.72:3000'; 
  
  static const _platform = MethodChannel('com.example.spam_blocker/channel');

  Future<Map<String, dynamic>> _handleResponse(http.Response response) async {
    final responseBody = json.decode(response.body);
    debugPrint('Response (${response.statusCode}): $responseBody');
    
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (responseBody is Map<String, dynamic> && responseBody['error'] != null) {
          // Some clean success responses might not have error field, or have it as false
           throw Exception(responseBody['error']);
      }
      return responseBody;
    } else if (response.statusCode == 403) {
      // 403 can mean Blocked or "Already Type 2" depending on context
      // We return the body so the caller can interpret 'status'
       return responseBody;
    } else if (response.statusCode == 401) {
       throw Exception("Unauthorized");
    } else {
      throw Exception(responseBody['error'] ?? 'A server error occurred.');
    }
  }

  /// Registers the user or checks existing status.
  /// POST /api/auth
  /// Body: { "mobileNo": "...", "deviceId": "..." }
  Future<RegisterResponse> register(String mobileNo, String deviceId) async {
    final url = Uri.parse('$_baseUrl/mobile/auth'); // Endpoint per 'mobile/auth/route.ts' -> /api/mobile/auth usually?
    // Wait, file path is src/app/mobile/auth/route.ts. 
    // In Next.js app router, this maps to /api/mobile/auth if inside src/app/api? 
    // OR if it's just src/app/mobile/auth, it might be /mobile/auth.
    // The previous code had _baseUrl = '.../api'. 
    // Assuming the user's backend structure maps src/app/mobile/auth/route.ts to /mobile/auth.
    // Let's assume the base URL includes /api if that's how it was setup, but I should probably try to be safe.
    // The previous code used `$_baseUrl/register`.
    // The user said "request is sent to SCB-main src/app/mobile/auth/route.ts file".
    // I shall assume the path is /mobile/auth relative to the root.
    // If _baseUrl is .../api, then maybe it is .../api/mobile/auth.
    
    // Let's update the path construction.
    // If I use the same _baseUrl, I should append /mobile/auth.
    
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'mobileNo': mobileNo,
          'deviceId': deviceId,
        }),
      );
      
      final data = await _handleResponse(response);
      return RegisterResponse.fromJson(data);
    } catch (e) {
      debugPrint('[BackendService] Register Error: $e');
      rethrow;
    }
  }

  /// Checks the session status.
  /// POST /api/session
  /// Body: { "token": "..." }
  Future<SessionResponse> checkSession(String token) async {
    final url = Uri.parse('$_baseUrl/mobile/session'); // Endpoint per 'mobile/session/route.ts'
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'token': token}),
      );
      final data = await _handleResponse(response);
      return SessionResponse.fromJson(data);
    } catch (e) {
       debugPrint('[BackendService] CheckSession Error: $e');
       rethrow;
    }
  }

  // --- NEW: Report Endpoints ---

  /// Submits a new number report to the backend.
  /// Corresponds to your PATCH /report endpoint.
  Future<void> submitReport({
    required String mobileNo,
  }) async {
    final token = await LocalAuthService().getAuthToken();
    if (token == null) throw Exception("No auth token found");
    
    Map<String, String> userProfile = await LocalAuthService().getUserProfile();
    final url = Uri.parse('$_baseUrl/report');
    try {
      final response = await http.patch(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'token': token,
          'mobileNo': mobileNo,
          'phone_number': userProfile['mobile'],
        }),
      );
      await _handleResponse(response);
    } catch (e) {
      debugPrint('[BackendService] SubmitReport Error: $e');
      rethrow;
    }
  }

  /// Fetches the user's report history from the backend.
  /// Corresponds to your POST /report endpoint.
  Future<List<Report>> getReports() async {
    final token = await LocalAuthService().getAuthToken();
    if (token == null) throw Exception("No auth token found");

    final url = Uri.parse('$_baseUrl/report');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'token': token}),
      );
      final data = await _handleResponse(response);
      final List<dynamic> reportData = data['data'];
      return reportData.map((json) => Report.fromJson(json)).toList();
    } catch (e) {
      debugPrint('[BackendService] GetReports Error: $e');
      rethrow;
    }
  }
}