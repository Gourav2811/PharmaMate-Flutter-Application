import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart'; // <-- ADDED: Fixes the 'FirebaseAuth', 'FirebaseAuthException', 'UserCredential' errors

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  // 🎨 Color Palette (Matching Teal Theme)
  final Color primaryTeal = const Color(0xFF00A389); // Main action color
  final Color accentLightMint = const Color(0xFFE0F7FA); // Lightest background accent for inputs
  final Color cardBackground = Colors.white;

  // Controllers
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  // Global key for form validation
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Firebase Loading State
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // 🚀 Firebase Sign Up Function 🚀
  void _signUp() async {
    // 1. Validate form locally
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true; // Start loading
    });

    try {
      // 2. Create user with Email and Password
      final UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword( // <-- FirebaseAuth and UserCredential now recognized
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // 3. Set display name (Username) in Firebase
      await userCredential.user?.updateDisplayName(_usernameController.text.trim());

      // 4. Success feedback and navigation
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Registration successful! Please log in.'),
          backgroundColor: primaryTeal,
        ),
      );

      // Navigate back to the Login screen
      Navigator.pop(context);

    } on FirebaseAuthException catch (e) { // <-- FirebaseAuthException now recognized
      String message;
      // Handle specific Firebase errors for user feedback
      if (e.code == 'weak-password') {
        message = 'The password is too weak.';
      } else if (e.code == 'email-already-in-use') {
        message = 'An account already exists for that email address.';
      } else if (e.code == 'invalid-email') {
        message = 'The email address is invalid.';
      } else {
        message = 'Registration failed: ${e.message}';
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
      // 5. Stop loading regardless of outcome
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
                height: 120, // Consistent size
              ),

              const SizedBox(height: 40),

              // Sign Up Card Container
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
                      // Header Icon
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: primaryTeal.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 40,
                          color: primaryTeal,
                        ),
                      ),

                      const SizedBox(height: 15),

                      // Sign Up Label
                      Text(
                        "CREATE ACCOUNT",
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: primaryTeal,
                          letterSpacing: 1.5,
                        ),
                      ),

                      const SizedBox(height: 30),

                      // Name Field
                      _buildTextField(
                        'Name',
                        Icons.person_outline,
                        _usernameController,
                      ),

                      const SizedBox(height: 20),

                      // Email Field
                      _buildTextField(
                        'Email',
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
                        obscureText: true,
                      ),

                      const SizedBox(height: 20),

                      // Confirm Password Field
                      _buildTextField(
                        'Confirm Password',
                        Icons.lock_reset_outlined,
                        _confirmPasswordController,
                        obscureText: true,
                      ),

                      const SizedBox(height: 30),

                      // Sign Up Button with Loading Indicator
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _signUp, // Disable when loading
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
                            "SIGN UP",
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

                      // Divider (Keeping this visual element)
                      Row(
                        children: [
                          Expanded(child: Divider(color: Colors.grey.shade300, thickness: 1)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10.0),
                            child: Text(
                              "or sign up with",
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                            ),
                          ),
                          Expanded(child: Divider(color: Colors.grey.shade300, thickness: 1)),
                        ],
                      ),

                      const SizedBox(height: 15),

                      // Social Media Icons (Kept as dummy placeholders for future implementation)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildSocialMediaButton('assets/images/google.png', () {}),
                          const SizedBox(width: 15),
                          _buildSocialMediaButton('assets/images/facebook.png', () {}),
                          const SizedBox(width: 15),
                          _buildSocialMediaButton('assets/images/insta.png', () {}),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Already registered text
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Already registered?",
                            style: TextStyle(fontSize: 14, color: Colors.black54),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context); // Go back to login page
                            },
                            child: Text(
                              "Login",
                              style: TextStyle(
                                color: primaryTeal,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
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
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 16, color: Colors.black87),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter your $label';
        }
        if (label == 'Confirm Password' && value != _passwordController.text) {
          return 'Passwords do not match';
        }
        if (label == 'Email' && !value.contains('@')) {
          return 'Please enter a valid email';
        }
        // Basic password length check
        if (label == 'Password' && value.length < 6) {
          return 'Password must be at least 6 characters.';
        }
        return null;
      },
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
        prefixIcon: Icon(icon, color: primaryTeal.withOpacity(0.7)),

        labelText: label,
        labelStyle: TextStyle(
          color: Colors.grey.shade600,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: TextStyle(
          color: primaryTeal,
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),

        filled: true,
        fillColor: accentLightMint.withOpacity(0.5),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryTeal.withOpacity(0.2), width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryTeal, width: 2.0),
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

  // Helper for Social Media Buttons
  Widget _buildSocialMediaButton(String imagePath, VoidCallback onTap) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.3),
            blurRadius: 4,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: IconButton(
        icon: Image.asset(imagePath, height: 25),
        onPressed: onTap,
      ),
    );
  }
}