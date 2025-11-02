import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // REQUIRED for fetching profile data

import 'login.dart';
import 'profileScreen.dart';

// Import the newly created screens (Ensure these files are consistent with the Teal theme)
import 'addMedicine.dart';
import 'viewMedicine.dart';
import 'updateMedicine.dart';
import 'deleteMedicine.dart';
import 'outOfStock.dart';
import 'nearExpiry.dart';
// Assuming 'sellMedicine.dart' contains the SellMedicineScreen class
import 'sellMedicine.dart';
import 'sellingDetails.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  // State to hold profile data for POS screen
  String _userName = 'Pharmacist';
  String _pharmacyName = 'Apex Pharmacy Solutions'; // Default/Fallback Name
  String _pharmacistName = 'Pharmacist Name';      // Default/Fallback Name
  bool _isProfileLoading = true;
  bool _isProfileComplete = false;

  // 🎨 Color Palette
  final Color primaryTeal = const Color(0xFF00A389);
  final Color accentLightMint = const Color(0xFFE0F7FA);
  final Color whiteBg = Colors.white;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  // 🚀 Function to load Pharmacist and Pharmacy name from Firestore 🚀
  Future<void> _loadProfileData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if(mounted) setState(() => _isProfileLoading = false);
      return;
    }

    final userId = user.uid;
    final appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');

    // Set fallback name from Firebase Auth
    _userName = user.displayName ?? user.email?.split('@').first ?? 'Pharmacist';

    // Construct the document path in the private user collection
    final docPath = FirebaseFirestore.instance
        .collection('artifacts')
        .doc(appId)
        .collection('users')
        .doc(userId)
        .collection('profile')
        .doc('pharmacist_data');

    try {
      final docSnapshot = await docPath.get();
      if (docSnapshot.exists) {
        final data = docSnapshot.data()!;

        final fetchedName = data['name'] ?? 'Pharmacist Name';
        final fetchedPharmacy = data['pharmacyName'] ?? 'Pharmacy Name Missing';

        // Update state with fetched data
        if (mounted) {
          setState(() {
            _pharmacistName = fetchedName;
            _pharmacyName = fetchedPharmacy;
            // Use the shorter name for the welcome text
            _userName = fetchedName.split(' ').first;
            _isProfileComplete = fetchedName.isNotEmpty && fetchedPharmacy.isNotEmpty;
          });
        }
      }
    } catch (e) {
      // Log or handle error, but proceed with default/fallback names
      debugPrint('Error loading profile data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isProfileLoading = false;
        });
      }
    }
  }

  // 🚀 Firebase Logout and Navigation 🚀
  void _onItemTapped(int index) async {
    // If the user taps on Home, update index and return
    if (index == 0) {
      setState(() {
        _selectedIndex = index;
      });
      return;
    }

    // Navigate to Profile
    if (index == 1) {
      _navigateToScreen(const PharmacistProfileScreen());
      return; // Do not update _selectedIndex for external navigations
    }

    // Handle Logout
    else if (index == 2) {
      final bool confirmLogout = await _showLogoutConfirmationDialog(context) ?? false;

      if (confirmLogout) {
        // --- LOGOUT LOGIC ---
        try {
          await FirebaseAuth.instance.signOut();
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const Login()),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error during logout: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  // Confirmation Dialog Widget (Unchanged)
  Future<bool?> _showLogoutConfirmationDialog(BuildContext context) async {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Text(
            'Confirm Logout',
            style: TextStyle(color: primaryTeal, fontWeight: FontWeight.bold),
          ),
          content: const Text('Are you sure you want to log out of Pharma Mate?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: primaryTeal.withOpacity(0.7)),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryTeal,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Logout',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  // Helper function for navigating to a new screen
  void _navigateToScreen(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
  }

  // Helper function for navigating to SellMedicineScreen with data
  void _navigateToSellMedicineScreen() {
    if (_isProfileLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile data is still loading. Please wait.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!_isProfileComplete) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please complete your profile (Pharmacist Name and Pharmacy Name are required) before selling.'),
          backgroundColor: Colors.red,
        ),
      );
      _navigateToScreen(const PharmacistProfileScreen());
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SellMedicineScreen(
          // Pass the fetched data to the SellMedicineScreen
          pharmacyName: _pharmacyName,
          pharmacistName: _pharmacistName,
        ),
      ),
    );
  }

  Widget _buildCard(String title, String imagePath, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: whiteBg,
          border: Border.all(color: accentLightMint, width: 2),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: primaryTeal.withOpacity(0.15),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.asset(
                imagePath,
                height: 70,
                width: 70,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.medication_liquid_outlined,
                  size: 70,
                  color: primaryTeal.withOpacity(0.7),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: whiteBg,
      body: SafeArea(
        child: _isProfileLoading
            ? Center(child: CircularProgressIndicator(color: primaryTeal))
            : SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Enhanced Header Section
              Padding(
                padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Image(
                          image: AssetImage("assets/images/logo.jpg"),
                          height: 60,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: accentLightMint,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: primaryTeal.withOpacity(0.2)),
                          ),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(
                                  text: "Welcome, ",
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.black54,
                                  ),
                                ),
                                TextSpan(
                                  text: _userName,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: primaryTeal,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      "Dashboard",
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: primaryTeal,
                      ),
                    ),
                    Text(
                      "Quick access to inventory management",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              // Grid of Cards
              Padding(
                padding: const EdgeInsets.all(15.0),
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 18,
                  mainAxisSpacing: 18,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    // Card Clickable Navigation (using the updated _buildCard)
                    _buildCard("Add Medicine", "assets/images/Add_Medicine.jpg",
                            () => _navigateToScreen(const AddMedicineScreen())),
                    _buildCard("View Medicine", "assets/images/List_Symbol.png",
                            () => _navigateToScreen(const ViewMedicineScreen())),
                    _buildCard("Update Medicine", "assets/images/Update.jpg",
                            () => _navigateToScreen(const UpdateMedicineScreen())),
                    _buildCard("Delete Medicine", "assets/images/Delete.jpg",
                            () => _navigateToScreen(const DeleteMedicineScreen())),
                    _buildCard("Out of Stock", "assets/images/Out_Of_Stock.jpg",
                            () => _navigateToScreen(const OutOfStockScreen())),
                    _buildCard("Near Expiry", "assets/images/Near_Expiry.jpg",
                            () => _navigateToScreen(const NearExpiryScreen())),
                    _buildCard("Sell Medicine", "assets/images/Sell_Medicine.jpg",
                        _navigateToSellMedicineScreen),
                    _buildCard("Selling Details",
                        "assets/images/Selling_Details.jpg",
                            () => _navigateToScreen(const SellingDetailsScreen())),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      // Enhanced Bottom Navigation Bar
      bottomNavigationBar: SafeArea(
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(25),
            topRight: Radius.circular(25),
          ),
          child: SizedBox(
            height: 60,
            child: BottomNavigationBar(
              currentIndex: _selectedIndex,
              onTap: _onItemTapped,
              iconSize: 22,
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
}