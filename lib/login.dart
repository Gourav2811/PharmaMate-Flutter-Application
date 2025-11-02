import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // <-- ADDED: Fixes the 'FirebaseAuth', 'FirebaseAuthException' errors
import 'package:flutter/services.dart';
import 'signUp.dart';
import 'homeScreen.dart';

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  // 🎨 Color Palette (Teal/Mint Theme with White Background)
  final Color primaryTeal = const Color(0xFF00A389); // Main action color
  final Color accentLightMint = const Color(0xFFE0F7FA); // Lightest background accent for inputs
  final Color cardBackground = Colors.white; // Explicitly white background for the card

  // Controllers for input fields (Renamed username to email for authentication logic)
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Global key for form validation
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Firebase Loading State
  bool _isLoading = false;

  // Toggle for password visibility
  bool _obscurePassword = true;


  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // 🚀 Firebase Sign In Function 🚀
  void _login() async {
    // 1. Validate form locally
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true; // Start loading
    });

    try {
      // 2. Sign user in with Email and Password
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // 3. Success feedback and navigation
      if (!mounted) return;
      // Navigate to the main application screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );

    } on FirebaseAuthException catch (e) { // <-- This type is now recognized
      String message;
      // Handle specific Firebase errors for user feedback
      if (e.code == 'user-not-found' || e.code == 'wrong-password') {
        message = 'Invalid email or password. Please try again.';
      } else if (e.code == 'invalid-email') {
        message = 'The email address is not valid.';
      } else if (e.code == 'too-many-requests') {
        message = 'Too many failed attempts. Try again later.';
      }
      else {
        message = 'Login failed: ${e.message}';
      }

      // Show error message
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.redAccent,
        ),
      );
    } catch (e) {
      // Handle generic errors
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('An unknown error occurred: ${e.toString()}'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      // 4. Stop loading regardless of outcome
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo Section
              const Image(
                image: AssetImage("assets/images/logo.jpg"),
                height: 120,
              ),

              const SizedBox(height: 40),

              // Enhanced Login Card Container
              Container(
                width: 350,
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 25),
                decoration: BoxDecoration(
                  color: cardBackground,
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: primaryTeal.withOpacity(0.1), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 25,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      // Login Icon
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: primaryTeal.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.lock_open_rounded,
                          size: 40,
                          color: primaryTeal,
                        ),
                      ),

                      const SizedBox(height: 15),

                      // Login Label
                      Text(
                        "LOGIN",
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: primaryTeal,
                          letterSpacing: 1.5,
                        ),
                      ),

                      const SizedBox(height: 30),

                      // Email Field (Changed from Username)
                      _buildTextField(
                        'Email Address',
                        Icons.email_outlined,
                        _emailController,
                        keyboardType: TextInputType.emailAddress,
                      ),

                      const SizedBox(height: 20),

                      // Password Field
                      _buildTextField(
                        'Password',
                        Icons.lock_outline,
                        _passwordController,
                        obscureText: _obscurePassword,
                      ),

                      const SizedBox(height: 10),

                      // Forgot Password Link
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            // Implement Forgot Password logic here (e.g., navigate to a ResetPassword screen)
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Forgot password functionality coming soon!'),
                                backgroundColor: primaryTeal,
                              ),
                            );
                          },
                          child: Text(
                            "Forgot Password?",
                            style: TextStyle(
                              color: primaryTeal,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),


                      const SizedBox(height: 20),

                      // Login Button with Loading Indicator
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _login, // Disable when loading
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryTeal,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 8,
                            shadowColor: primaryTeal.withOpacity(0.5),
                          ),
                          child: _isLoading
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Text(
                            "LOGIN",
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 25),

                      // Sign Up Link
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Don't have an account?",
                            style: TextStyle(fontSize: 14, color: Colors.black54),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const SignUpScreen()),
                              );
                            },
                            child: Text(
                              "Register",
                              style: TextStyle(
                                color: primaryTeal,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper Widget for modern TextField style with Floating Label
  Widget _buildTextField(
      String label,
      IconData icon,
      TextEditingController controller,
      {bool obscureText = false, TextInputType keyboardType = TextInputType.text}
      ) {
    // Determine if this is the password field to show the visibility toggle
    final isPasswordField = (label == 'Password');

    return TextFormField(
      controller: controller,
      obscureText: obscureText && _obscurePassword, // Use local state for toggle
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 16, color: Colors.black87),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter your $label';
        }
        if (label == 'Email Address' && !value.contains('@')) {
          return 'Please enter a valid email address';
        }
        return null;
      },
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
        prefixIcon: Icon(icon, color: primaryTeal.withOpacity(0.7)),

        // Conditional suffix icon for password visibility toggle
        suffixIcon: isPasswordField
            ? IconButton(
          icon: Icon(
            _obscurePassword ? Icons.visibility_off : Icons.visibility,
            color: primaryTeal.withOpacity(0.7),
          ),
          onPressed: () {
            setState(() {
              _obscurePassword = !_obscurePassword;
            });
          },
        )
            : null,

        // Floating Label Implementation
        labelText: label, // This is the text that floats
        labelStyle: TextStyle(
          color: Colors.grey.shade600, // Color when inside
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: TextStyle(
          color: primaryTeal, // Color when floated (focused)
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),

        // Input appearance settings
        filled: true,
        fillColor: accentLightMint.withOpacity(0.5),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryTeal.withOpacity(0.2), width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryTeal, width: 2.0), // Teal focus border
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 2.0),
        ),
      ),
    );
  }
}