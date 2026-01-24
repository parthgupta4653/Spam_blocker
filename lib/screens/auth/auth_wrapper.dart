import 'package:flutter/material.dart';
import 'package:spam_blocker/api/backend_service.dart';
import 'package:spam_blocker/api/local_storage_service.dart';
import 'package:spam_blocker/api/permissions.dart'; // Ensure this file is clean of firebase
import '../main/main_screen_container.dart';
import 'request_access_screen.dart';
import 'splash_screen.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final BackendService _backendService = BackendService();
  final LocalAuthService _localAuthService = LocalAuthService();
  late Future<int> _authStatusFuture;

  @override
  void initState() {
    super.initState();
    // Start the status check immediately
    _authStatusFuture = _checkBackendStatus();
    _checkPermissions();
  }

  void _checkPermissions() async {
    // Use a post-frame callback to ensure context is available
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // Assuming hasPermissions() is safe to use without Firebase
      final permissionGranted = await hasPermissions();
      if (!permissionGranted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Grant Permissions"),
            content: const Text("Make this the default 'Caller ID & spam' and 'Call screening' app in your phone's settings."),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text("Later")
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  changeDefaultApps();
                },
                child: const Text("Open Settings")
              )
            ],
          ),
        );
      }
    });
  }

  /// Checks if we have a token, then verifies it with backend.
  /// Returns user type:
  ///   -1 = No token (first-time user)
  ///    0 = Pending
  ///    1 = Authorized
  ///    2 = Blocked
  Future<int> _checkBackendStatus() async {
    try {
      final authToken = await _localAuthService.getAuthToken();
      if (authToken == null) {
        return -1; // No token - first-time user
      }

      final response = await _backendService.checkSession(authToken);
      
      
      // Update local user type in case it changed
      final int userType = response.type ?? 0;
      await _localAuthService.saveUserType(userType);

      return userType;


    } catch (e) {
      debugPrint("Error checking backend status: $e");
      
      
      // If explicitly unauthorized (invalid token), clear and logout
      if (e.toString().contains("Unauthorized")) {
         await _localAuthService.clearAllData();
         return -1; // No token after clearing - show register screen
      }
      
      // For network errors, fall back to cached user type
      // This allows offline access to continue using last known state
      final cachedType = await _localAuthService.getUserType();
      if (cachedType != null) {
        debugPrint("Network error, using cached type: $cachedType");
        return cachedType;
      }
      
      // If no cached type exists, return -1 for register screen
      return -1;
    }
  }

  @override
  Widget build(BuildContext context) {
      return FutureBuilder<int>(
        future: _authStatusFuture,
        builder: (context, statusSnapshot) {
          if (statusSnapshot.connectionState == ConnectionState.waiting) {
            return const SplashScreen();
          }

          final userType = statusSnapshot.data ?? -1;
          
          // TYPE MAPPING:
          // -1 = No token (first-time user) -> Register Screen
          //  0 = Pending (Not Accepted) -> Pending Screen
          //  1 = Authorized (Accepted) -> Home
          //  2 = Blocked (Not Authorized) -> Blocked/Kicked Screen
          
          if (userType == -1) {
            // First-time user or no token - show plain register screen
            return const RequestAccessScreen();
          } else if (userType == 1) {
            // User is accepted/authorized
            return const MainScreenContainer();
          } else if (userType == 0) {
             // User is pending
             return const RequestAccessScreen(showPendingMessage: true);
          } else if (userType == 2) {
             // User is blocked
             return const RequestAccessScreen(wasKickedOut: true);
          } else {
             // Unknown/default - show register screen
             return const RequestAccessScreen();
          }
        },
      );
  }
}
