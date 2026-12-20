import 'package:flutter/material.dart';
import '../utils/theme.dart';
import 'responder_dashboard.dart';

/// Responder login screen where responders enter their ID to access the dashboard.
/// In a full implementation, this would validate against a backend auth service.
class ResponderLoginScreen extends StatefulWidget {
  @override
  State<ResponderLoginScreen> createState() => _ResponderLoginScreenState();
}

class _ResponderLoginScreenState extends State<ResponderLoginScreen> {
  final _responderIdController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  Future<void> _login() async {
    final responderId = _responderIdController.text.trim();
    if (responderId.isEmpty) {
      setState(() => _error = 'Please enter your responder ID');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    // Simulate API call - in full implementation would call auth endpoint
    await Future.delayed(const Duration(seconds: 1));

    setState(() {
      _isLoading = false;
    });

    // Navigate to dashboard with the responder ID
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResponderDashboard(responderId: responderId),
      ),
    );
  }

  @override
  void dispose() {
    _responderIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Responder Login'),
        centerTitle: true,
      ),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.person_outline,
                      size: 80,
                      color: AppColors.navy,
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Responder Login',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Enter your responder ID to access your dashboard',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textMuted,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _responderIdController,
                      decoration: InputDecoration(
                        labelText: 'Responder ID',
                        hintText: 'Enter your ID',
                        prefixIcon: const Icon(Icons.person),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        errorText: _error,
                      ),
                      keyboardType: TextInputType.text,
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _login,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Login',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}