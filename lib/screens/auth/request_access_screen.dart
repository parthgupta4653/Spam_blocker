import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:country_picker/country_picker.dart';
import '../../api/backend_service.dart';
import '../../api/local_storage_service.dart';
import '../main/main_screen_container.dart';

class RequestAccessScreen extends StatefulWidget {
  final bool wasKickedOut;
  final bool showPendingMessage;

  const RequestAccessScreen({
    super.key,
    this.wasKickedOut = false,
    this.showPendingMessage = false,
  });

  @override
  State<RequestAccessScreen> createState() => _RequestAccessScreenState();
}

class _RequestAccessScreenState extends State<RequestAccessScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mobileController = TextEditingController();

  final BackendService _backendService = BackendService();
  final LocalAuthService _localAuthService = LocalAuthService();

  bool _isLoading = false;
  bool _requestSent = false;
  
  // Cached data for pending/blocked screens
  String? _cachedPhoneNumber;
  String? _cachedDeviceId;
  
  // Default country
  Country _selectedCountry = Country(
    phoneCode: '91',
    countryCode: 'IN',
    e164Sc: 0,
    geographic: true,
    level: 1,
    name: 'India',
    example: '9123456789',
    displayName: 'India (IN) [+91]',
    displayNameNoCountryCode: 'India (IN)',
    e164Key: '91-IN-0',
  );

  @override
  void initState() {
    super.initState();
    _loadCachedData();
    
    if (widget.wasKickedOut) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showErrorSnackbar('Your device access has been revoked.');
      });
    }
    if (widget.showPendingMessage) {
      _requestSent = true;
    }
  }
  
  
  /// Load cached phone number and device ID for display
  /// Only loads device ID if user has already registered (has cached phone)
  Future<void> _loadCachedData() async {
    final profile = await _localAuthService.getUserProfile();
    
    if (mounted) {
      setState(() {
        _cachedPhoneNumber = profile['mobile'];
      });
      
      // Only load device ID if user has already registered
      // This prevents UUID generation on first app launch
      if (_cachedPhoneNumber != null) {
        final deviceId = await _localAuthService.getDeviceId();
        if (mounted) {
          setState(() {
            _cachedDeviceId = deviceId;
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _registerUser() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final mobileNumber = '+${_selectedCountry.phoneCode}${_mobileController.text.trim()}';
      final deviceId = await _localAuthService.getDeviceId();

      debugPrint('Registering: $mobileNumber, DeviceID: $deviceId');

      final response = await _backendService.register(mobileNumber, deviceId);

      if (response.error != null) {
         throw Exception(response.error);
      }

      // If we got a token, save it
      if (response.token != null) {
        await _localAuthService.saveAuthToken(response.token!);
      }
      
      // Save profile locally for reference
      await _localAuthService.saveUserProfile({
        'mobile': mobileNumber,
      });

      // Handle based on response status/type/token
      // TYPE MAPPING:
      // 1 = Authorized -> Go to Home
      // 0 = Pending -> Success Widget (Pending)
      // 2 = Blocked -> Error Snackbar
      
      final int userType = response.type ?? 0;

      if (userType == 1) {
         // Approved user
         if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const MainScreenContainer()),
            (route) => false,
          );
        }
      } else if (userType == 0) {
         // Pending user
         if (mounted) {
           setState(() {
             _requestSent = true;
           });
         }
      } else if (userType == 2) {
         // Blocked user
         _showErrorSnackbar("Your number is not authorized to use this application.");
      }
      
    } catch (e) {
      debugPrint('Registration Error: $e');
      // If "blocked", show blocked message?
      String msg = e.toString();
      if (msg.contains("blocked")) {
         _showErrorSnackbar("Your number is blocked from accessing this service.");
      } else {
         _showErrorSnackbar("Registration failed: ${msg.replaceAll('Exception: ', '')}");
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showErrorSnackbar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Request Access')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: _requestSent ? _buildSuccessWidget() : _buildFormWidget(),
        ),
      ),
    );
  }

  Widget _buildFormWidget() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Welcome',
             textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 10),
          Text(
            'Enter your mobile number to register.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 30),
          TextFormField(
            controller: _mobileController,
            decoration: InputDecoration(
              labelText: 'Mobile Number',
              border: const OutlineInputBorder(),
              prefixIcon: Container(
                padding: const EdgeInsets.all(8.0),
                child: InkWell(
                  onTap: () {
                    showCountryPicker(
                      context: context,
                      countryListTheme: CountryListThemeData(
                        bottomSheetHeight: 500,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      onSelect: (country) {
                        setState(() {
                          _selectedCountry = country;
                        });
                      },
                    );
                  },
                  child: Text(
                    '${_selectedCountry.flagEmoji} +${_selectedCountry.phoneCode}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            validator: (value) {
              if (value!.isEmpty) return 'Please enter your mobile number';
              if (value.length != 10) return 'Mobile number must be 10 digits';
              return null;
            },
          ),
          const SizedBox(height: 30),
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _registerUser,
                    child: const Text('Register'),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildSuccessWidget() {
    // Determine the message based on whether we're showing kicked out or pending
    final String title = widget.wasKickedOut ? 'Access Revoked' : 'Registration Submitted';
    final IconData icon = widget.wasKickedOut ? Icons.block : Icons.check_circle_outline;
    final Color iconColor = widget.wasKickedOut ? Colors.red : Colors.green;
    
    // Build info text with cached data
    String infoText;
    if (widget.wasKickedOut) {
      infoText = _cachedPhoneNumber != null 
          ? 'Access for $_cachedPhoneNumber has been revoked.'
          : 'Your device access has been revoked.';
    } else {
      infoText = _cachedPhoneNumber != null
          ? 'Your registration for $_cachedPhoneNumber is pending verification. Please wait until an administrator approves your request.'
          : 'Your account is pending verification. Please wait until an administrator approves your request.';
    }
    
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: iconColor, size: 80),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 10),
        Text(
          infoText,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (_cachedDeviceId != null) ...[
          const SizedBox(height: 10),
          Text(
            'Device ID: ${_cachedDeviceId!.substring(0, 8)}...',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.grey,
              fontFamily: 'monospace',
            ),
          ),
        ],
        const SizedBox(height: 30),
        ElevatedButton(
          onPressed: () {
             // Optional: Allow them to check status again manually or just wait
             // Since AuthWrapper checks on init, they can just restart the app
             // Or we could implement a manual refresh here.
             setState(() {
               // Trigger a rebuild of parent? 
               // For now just show a snackbar
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(content: Text('Please restart the app to check status if approved.')),
               );
             });
          },
          child: const Text('Refresh Status'),
        )
      ],
    );
  }
}
