import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async'; // Import for StreamSubscription
import 'login.dart';
import 'homeScreen.dart'; // Ensure this points to your updated HomeScreen

class PharmacistProfileScreen extends StatefulWidget {
  const PharmacistProfileScreen({super.key});

  @override
  State<PharmacistProfileScreen> createState() => _PharmacistProfileScreenState();
}

class _PharmacistProfileScreenState extends State<PharmacistProfileScreen> {
  // 🎨 Color Palette
  final Color primaryTeal = const Color(0xFF00A389);
  final Color accentLightMint = const Color(0xFFE0F7FA);
  final Color whiteBg = Colors.white;

  // 🚀 Firebase Instances and State 🚀
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late StreamSubscription<User?> _authStateSubscription;

  String _userId = '';
  bool _isLoading = true;
  bool _isEditing = true;

  // Controllers
  final TextEditingController nameController = TextEditingController();
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController addressController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController ageController = TextEditingController();
  final TextEditingController pharmacyNameController = TextEditingController();
  final TextEditingController gstController = TextEditingController();

  String _currentGender = "Female";
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    // 1. Setup Auth State Listener
    _setupAuthStateListener();
  }

  // --- GETTERS FOR PROFILE DATA (USED IN HEADER) ---

  // Getter for the Pharmacist Name (Profile Header)
  String get _pharmacistDisplayName {
    return nameController.text.isNotEmpty ? nameController.text : "Profile Incomplete";
  }

  // Getter for the Pharmacy Name (Not directly used in this screen, but good practice)
  String get _pharmacyNameForDisplay {
    return pharmacyNameController.text.isNotEmpty ? pharmacyNameController.text : "Pharmacy Name Missing";
  }

  // --- FIREBASE SETUP & DATA LOADING ---

  void _setupAuthStateListener() {
    _authStateSubscription = _auth.authStateChanges().listen((user) {
      if (mounted) {
        if (user != null && user.uid != _userId) {
          // New user (or initial sign-in confirmed)
          _userId = user.uid;
          emailController.text = user.email ?? '';
          usernameController.text = user.email?.split('@').first ?? '';
          _loadUserData();
        } else if (user == null) {
          // No user found, should only happen after explicit logout
          _userId = '';
          setState(() => _isLoading = false);
        }
      }
    });

    // If already signed in when initState runs, trigger load immediately
    final user = _auth.currentUser;
    if (user != null && _userId.isEmpty) {
      _userId = user.uid;
      emailController.text = user.email ?? '';
      usernameController.text = user.email?.split('@').first ?? '';
      _loadUserData();
    } else if (user == null && _isLoading) {
      // If we are still loading but no user is found, stop loading.
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Function to load user data from Firestore
  Future<void> _loadUserData() async {
    if (_userId.isEmpty) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    setState(() {
      _isLoading = true; // Set loading state before Firestore call
    });

    // Construct the document path in the private user collection
    final docPath = _firestore
        .collection('artifacts')
        .doc(const String.fromEnvironment('app_id', defaultValue: 'default-app-id'))
        .collection('users')
        .doc(_userId)
        .collection('profile')
        .doc('pharmacist_data');

    try {
      final docSnapshot = await docPath.get();
      if (docSnapshot.exists) {
        final data = docSnapshot.data()!;

        // Populate controllers with fetched data
        nameController.text = data['name'] ?? '';
        phoneController.text = data['phone'] ?? '';
        addressController.text = data['address'] ?? '';
        ageController.text = data['age'] ?? '';
        pharmacyNameController.text = data['pharmacyName'] ?? '';
        gstController.text = data['gst'] ?? '';
        _currentGender = data['gender'] ?? 'Female';

        // Check if the profile is reasonably complete
        bool profileComplete = nameController.text.isNotEmpty && pharmacyNameController.text.isNotEmpty;
        _isEditing = !profileComplete;
      } else {
        // No profile data exists, start in edit mode to create one
        _isEditing = true;
      }
    } catch (e) {
      if (mounted) {
        _isEditing = true;
        // Display the Firebase connection error
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading profile data: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent,),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }


  @override
  void dispose() {
    _authStateSubscription.cancel(); // Cancel the stream subscription
    nameController.dispose();
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    addressController.dispose();
    phoneController.dispose();
    ageController.dispose();
    pharmacyNameController.dispose();
    gstController.dispose();
    super.dispose();
  }

  // --- DATA SAVING ---

  void _saveProfile() async {
    if (_formKey.currentState!.validate()) {
      if (_userId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Authentication error. Please re-login.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      setState(() {
        _isLoading = true;
      });

      final profileData = {
        'name': nameController.text,
        'username': usernameController.text,
        'email': emailController.text,
        'phone': phoneController.text,
        'address': addressController.text,
        'age': ageController.text,
        'pharmacyName': pharmacyNameController.text,
        'gst': gstController.text,
        'gender': _currentGender,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Construct the document path
      final docPath = _firestore
          .collection('artifacts')
          .doc(const String.fromEnvironment('app_id', defaultValue: 'default-app-id'))
          .collection('users')
          .doc(_userId)
          .collection('profile')
          .doc('pharmacist_data');

      try {
        await docPath.set(profileData, SetOptions(merge: true));

        if (mounted) {
          bool profileComplete = nameController.text.isNotEmpty && pharmacyNameController.text.isNotEmpty;
          setState(() {
            _isEditing = !profileComplete;
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Profile updated successfully!', style: TextStyle(color: whiteBg)),
              backgroundColor: primaryTeal,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error saving profile: $e', style: const TextStyle(color: Colors.white)),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill out all required fields to complete your profile.', style: TextStyle(color: Colors.white)),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _toggleEditMode() {
    setState(() {
      _isEditing = !_isEditing;
    });
  }

  @override
  Widget build(BuildContext context) {
    final double headerHeight = MediaQuery.of(context).size.height * 0.30;

    final Icon actionIcon = _isEditing
        ? const Icon(Icons.check_rounded, color: Colors.white, size: 30)
        : const Icon(Icons.edit, color: Colors.white, size: 30);

    final Color actionColor = _isEditing ? primaryTeal : primaryTeal.withOpacity(0.7);

    return Scaffold(
      backgroundColor: whiteBg,
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primaryTeal))
          : SingleChildScrollView(
        child: Column(
          children: [
            // Header Container (Teal Section)
            Container(
              height: headerHeight,
              width: double.infinity,
              padding: const EdgeInsets.only(top: 30, bottom: 20),
              decoration: BoxDecoration(
                color: primaryTeal,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
                boxShadow: [
                  BoxShadow(
                    color: primaryTeal.withOpacity(0.4),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  // Back Button and Title
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 28),
                          onPressed: () {
                            Navigator.pop(context);
                          },
                        ),
                        Expanded(
                          child: Text(
                            _isEditing ? "Complete Your Profile" : "Pharmacist Profile",
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 50),
                      ],
                    ),
                  ),

                  const SizedBox(height: 15),

                  // Profile Picture with Edit Icon
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 40,
                          backgroundColor: accentLightMint,
                          child: Icon(Icons.person_pin, size: 50, color: primaryTeal.withOpacity(0.7)),
                        ),
                      ),
                      // Only show image edit icon when editing
                      if (_isEditing)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GestureDetector(
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Image selection feature is coming soon!')),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.amber,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(Icons.edit, size: 18, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  // Use the getter for the display name
                  Text(
                    _pharmacistDisplayName,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  
                ],
              ),
            ),

            // Input Fields Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 30),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // --- PHARMACY DETAILS (CRITICAL FOR BILLING) ---
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "PHARMACY DETAILS (REQUIRED)",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Divider(color: Colors.black38, height: 20),

                    _buildTextField("Pharmacy Name", pharmacyNameController, Icons.local_pharmacy_outlined, isEditable: _isEditing, validator: (v) => (v == null || v.isEmpty) ? 'Pharmacy name is required on the bill.' : null),
                    _buildTextField("GST Number", gstController, Icons.receipt_long_outlined, isEditable: _isEditing, validator: (v) => (v == null || v.isEmpty) ? 'GST is required for billing.' : null),

                    const SizedBox(height: 30),

                    // --- PHARMACIST PERSONAL DETAILS ---
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "PERSONAL DETAILS (REQUIRED)",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Divider(color: Colors.black38, height: 20),

                    _buildTextField("Pharmacist Name", nameController, Icons.badge_outlined, isEditable: _isEditing),
                    _buildTextField("Username", usernameController, Icons.account_circle_outlined, isEditable: false),
                    _buildTextField("Email", emailController, Icons.mail_outline, keyboardType: TextInputType.emailAddress, isEditable: false),
                    _buildTextField("Phone No.", phoneController, Icons.phone_outlined, keyboardType: TextInputType.phone, isEditable: _isEditing),
                    _buildTextField("Address", addressController, Icons.location_on_outlined, maxLines: 2, isEditable: _isEditing),
                    _buildTextField("Age", ageController, Icons.calendar_month_outlined, keyboardType: TextInputType.number, isEditable: _isEditing),

                    _buildTextField("Password", passwordController, Icons.lock_outline, obscure: true, isEditable: _isEditing, validator: (v) => (v == null || v.isEmpty) ? 'Password is required.' : null),

                    // Gender Selection
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Gender",
                        style: TextStyle(
                          fontSize: 14,
                          color: primaryTeal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        _buildRadio("Male", enabled: _isEditing),
                        _buildRadio("Female", enabled: _isEditing),
                        _buildRadio("Other", enabled: _isEditing),
                      ],
                    ),
                    const SizedBox(height: 30),


                    // Conditional Save Changes Button
                    if (_isEditing)
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _saveProfile,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryTeal,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 8,
                          ),
                          child: Text(_isLoading ? "SAVING..." : "SAVE & COMPLETE PROFILE",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                              )),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),

      // Floating Action Button for Edit/Cancel/Save Toggle
      floatingActionButton: FloatingActionButton(
        onPressed: _isLoading ? null : (_isEditing ? _saveProfile : _toggleEditMode),
        backgroundColor: actionColor,
        child: actionIcon,
      ),

      // Bottom Navigation Bar (Matching HomeScreen)
      bottomNavigationBar: SafeArea(
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(25),
            topRight: Radius.circular(25),
          ),
          child: SizedBox(
            height: 60,
            child: BottomNavigationBar(
              currentIndex: 1, // Profile index
              iconSize: 22,
              onTap: (index) {
                // When navigating to Home, we simply go back to HomeScreen,
                // which is now responsible for loading the latest profile data.
                if (index == 0) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => const HomeScreen()),
                  );
                } else if (index == 2) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => const Login()),
                  );
                }
              },
              backgroundColor: primaryTeal,
              selectedItemColor: Colors.white,
              unselectedItemColor: Colors.white70,
              type: BottomNavigationBarType.fixed,
              items: const [
                BottomNavigationBarItem(
                  icon: ImageIcon(AssetImage("assets/images/home.png")),
                  label: "Home",
                ),
                BottomNavigationBarItem(
                  icon: ImageIcon(AssetImage("assets/images/profile.png")),
                  label: "Profile",
                ),
                BottomNavigationBarItem(
                  icon: ImageIcon(AssetImage("assets/images/logout.png")),
                  label: "Logout",
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 🛠️ Helper Method for Modern Floating Label Text Fields
  Widget _buildTextField(
      String label,
      TextEditingController controller,
      IconData icon,
      {bool obscure = false, TextInputType keyboardType = TextInputType.text, int maxLines = 1, required bool isEditable, String? Function(String?)? validator}
      ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        maxLines: maxLines,
        readOnly: !isEditable,
        style: const TextStyle(fontSize: 16, color: Colors.black87),
        validator: validator ?? (value) {
          if (isEditable && (value == null || value.isEmpty)) {
            return '$label is required.';
          }
          if (label == "Email" && (value != null && !value.contains('@'))) {
            return 'Enter a valid email.';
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
          fillColor: isEditable ? accentLightMint.withOpacity(0.5) : accentLightMint.withOpacity(0.2),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isEditable ? primaryTeal.withOpacity(0.2) : Colors.grey.shade300, width: 1.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isEditable ? primaryTeal : Colors.grey.shade400, width: 2.0),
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
      ),
    );
  }

  // 🛠️ Helper Method for Themed Radio Buttons
  Widget _buildRadio(String value, {required bool enabled}) {
    return Expanded(
      child: Opacity(
        opacity: enabled ? 1.0 : 0.6,
        child: Row(
          children: [
            Radio<String>(
              value: value,
              groupValue: _currentGender,
              activeColor: primaryTeal,
              onChanged: enabled ? (val) {
                setState(() => _currentGender = val!);
              } : null,
              visualDensity: const VisualDensity(horizontal: VisualDensity.minimumDensity),
            ),
            Text(value, style: const TextStyle(fontSize: 14, color: Colors.black87)),
          ],
        ),
      ),
    );
  }
}