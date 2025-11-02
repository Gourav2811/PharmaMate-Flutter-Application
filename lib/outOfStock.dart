import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class OutOfStockScreen extends StatefulWidget {
  const OutOfStockScreen({super.key});

  @override
  State<OutOfStockScreen> createState() => _OutOfStockScreenState();
}

class _OutOfStockScreenState extends State<OutOfStockScreen> {
  // 🎨 Color Palette (Consistent with Teal Theme)
  final Color primaryTeal = const Color(0xFF00A389); // Main action color
  final Color accentLightMint = const Color(0xFFE0F7FA); // Light background accent
  final Color lowStockYellow = const Color(0xFFFFC107); // Warning/Low stock color
  final Color outOfStockRed = const Color(0xFFE53935); // Out of stock color
  final Color whiteBg = Colors.white;

  // 🚀 Firebase Instances 🚀
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');
  String _userId = '';

  // Search Controller
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // 🚀 Reorder point based on total UNITS available (e.g., 50 tablets) 🚀
  final int _reorderPointUnits = 50;

  @override
  void initState() {
    super.initState();
    _userId = _auth.currentUser?.uid ?? 'unknown_user';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // 🧠 Firestore Stream
  Stream<QuerySnapshot<Map<String, dynamic>>> _medicineStream() {
    if (_userId.isEmpty || _userId == 'unknown_user') {
      return const Stream.empty();
    }
    return _firestore
        .collection('artifacts')
        .doc(_appId)
        .collection('users')
        .doc(_userId)
        .collection('inventory')
        .orderBy('name')
        .snapshots();
  }

  // --- Helper to safely get total units ---
  int _getTotalUnits(Map<String, dynamic> data) {
    // CRITICAL FIX: Use the 'totalStockInUnits' field
    final dynamic units = data['totalStockInUnits'];
    if (units == null) return 0;
    if (units is int) return units;
    if (units is double) return units.toInt();
    if (units is String) return int.tryParse(units) ?? 0;
    return 0;
  }

  // --- Filtering Logic for Low/Out of Stock Items (on Stream Data) ---
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterLowStock(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    // 1. Filter by stock level (Total Units)
    final lowOrOut = docs.where((doc) {
      final data = doc.data();
      final totalUnits = _getTotalUnits(data);
      // Filter items where total units is less than or equal to the reorder point
      return totalUnits <= _reorderPointUnits;
    }).toList();

    // 2. Apply search query
    if (_searchQuery.isEmpty) {
      return lowOrOut;
    }
    final query = _searchQuery.toLowerCase();
    return lowOrOut.where((doc) {
      final data = doc.data();
      final id = (data['medicineId'] ?? '').toString().toLowerCase();
      final name = (data['name'] ?? '').toString().toLowerCase();
      final batch = (data['batchNo'] ?? '').toString().toLowerCase();
      return id.contains(query) || name.contains(query) || batch.contains(query);
    }).toList();
  }


  // --- Search Bar Widget ---
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 20),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
        decoration: InputDecoration(
          labelText: 'Search Low Stock Items (Name, ID, or Batch)',
          labelStyle: TextStyle(color: primaryTeal),
          floatingLabelBehavior: FloatingLabelBehavior.never,
          prefixIcon: Icon(Icons.search, color: primaryTeal.withOpacity(0.7)),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            icon: const Icon(Icons.clear, color: Colors.grey),
            onPressed: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
          )
              : null,
          filled: true,
          fillColor: accentLightMint.withOpacity(0.5),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide(color: primaryTeal, width: 2.0),
          ),
        ),
      ),
    );
  }

  // --- List Item Builder (UPDATED) ---
  Widget _buildMedicineTile(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> medicine = doc.data();

    // 🚀 Get total units 🚀
    final int totalUnits = _getTotalUnits(medicine);
    final int currentBoxes = medicine['boxesAvailable'] ?? 0;
    final bool isOutOfStock = totalUnits == 0;

    // Determine the status text and color
    String statusText;
    Color statusColor;

    if (isOutOfStock) {
      statusText = 'OUT OF STOCK';
      statusColor = outOfStockRed;
    } else {
      statusText = 'LOW STOCK';
      statusColor = lowStockYellow;
    }

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        // Add a colored border to emphasize urgency
        side: BorderSide(color: statusColor.withOpacity(0.5), width: 1.5),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(
          isOutOfStock ? Icons.inventory_2_outlined : Icons.low_priority,
          color: statusColor,
          size: 30,
        ),
        title: Text(
          medicine['name'] ?? 'N/A Name',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        // 🌟 SUBTITLE WIDGET UPDATED TO INCLUDE STATUS CHIP 🌟
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            // Original subtitle text
            Text(
              '${medicine['company'] ?? 'N/A Company'} | Batch: ${medicine['batchNo'] ?? 'N/A'}',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8), // Spacing between info and status

            // Status Row (Current Trailing content moved here)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Total Units and Boxes Info
                Text(
                  '${currentBoxes} Boxes | ${totalUnits} Units Total',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.black87),
                ),

                // Status Chip (The part that was on the right)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: isOutOfStock ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        // 1. Trailing is removed or set to null
        trailing: null,
        onTap: () {
          // Action: Show details or navigate to the Update/Order screen
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Action: Reorder ${medicine['name']}'),
              backgroundColor: primaryTeal,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_userId.isEmpty || _userId == 'unknown_user') {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Low & Out of Stock', style: TextStyle(color: Colors.white)),
          backgroundColor: primaryTeal,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: const Center(
          child: Text('User not authenticated. Please log in.', style: TextStyle(fontSize: 16)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: whiteBg,
      appBar: AppBar(
        title: const Text('Low & Out of Stock', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: primaryTeal,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 4,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Text(
              // Updated header text to reference units
              "Items Needing Reorder (Below $_reorderPointUnits Units)",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: primaryTeal,
              ),
            ),
            const SizedBox(height: 10),

            // Search Bar
            _buildSearchBar(),

            // List View of Low Stock Items (StreamBuilder)
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _medicineStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Error loading data: ${snapshot.error}'));
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(child: Text('Inventory is empty.', style: TextStyle(fontSize: 16, color: Colors.grey.shade400)));
                  }

                  // Filter the live data
                  final lowStockDocs = _filterLowStock(snapshot.data!.docs);

                  if (lowStockDocs.isEmpty) {
                    return Center(
                      child: Text(
                        _searchQuery.isEmpty
                        // Updated success message to reference units
                            ? 'Great! All inventory levels are currently healthy (above $_reorderPointUnits units).'
                            : 'No low stock medicines found matching "$_searchQuery".',
                        style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: lowStockDocs.length,
                    itemBuilder: (context, index) {
                      return _buildMedicineTile(lowStockDocs[index]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}