import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NearExpiryScreen extends StatefulWidget {
  const NearExpiryScreen({super.key});

  @override
  State<NearExpiryScreen> createState() => _NearExpiryScreenState();
}

class _NearExpiryScreenState extends State<NearExpiryScreen> {
  // 🎨 Color Palette
  final Color primaryTeal = const Color(0xFF00A389);
  final Color accentLightMint = const Color(0xFFE0F7FA);
  final Color nearExpiryOrange = const Color(0xFFFF9800);
  final Color expiredRed = const Color(0xFFD32F2F);
  final Color whiteBg = Colors.white;

  // 🚀 Firebase Instances 🚀
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');
  String _userId = '';

  // Search Controller
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // --- Expiry Threshold (UPDATED TO 90 DAYS) ---
  final Duration _nearExpiryThreshold = const Duration(days: 90);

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
        .orderBy('expiryDate') // Order by expiry date for efficiency
        .snapshots();
  }

  // --- Helper to safely parse expiry date ---
  DateTime? _getExpiryDate(Map<String, dynamic> data) {
    final dynamic exp = data['expiryDate'];
    if (exp is Timestamp) {
      return exp.toDate();
    } else if (exp is String) {
      try {
        return DateTime.parse(exp);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  // --- Filtering Logic ---
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterNearExpiry(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final now = DateTime.now();
    final expiryLimit = now.add(_nearExpiryThreshold);

    // 1. Filter by expiry date
    final nearOrExpired = docs.where((doc) {
      final data = doc.data();
      final expiryDate = _getExpiryDate(data);

      if (expiryDate == null) return false; // Skip if date is missing/invalid

      // Item is shown if it is in the past (expired) OR if it is before/on the expiry limit.
      return expiryDate.isBefore(expiryLimit);
    }).toList();

    // 2. Apply search query
    if (_searchQuery.isEmpty) {
      return nearOrExpired;
    }
    final query = _searchQuery.toLowerCase();
    return nearOrExpired.where((doc) {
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
          labelText: 'Search Near Expiry Items (Name, ID, or Batch)',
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
    final medicine = doc.data();
    final expiryDate = _getExpiryDate(medicine);

    // Check for invalid date
    if (expiryDate == null) {
      return Container();
    }

    final now = DateTime.now();
    final daysToExpiry = expiryDate.difference(now).inDays;
    final bool isExpired = daysToExpiry < 0;

    // Determine the status text and color
    String statusText;
    Color statusColor;
    IconData statusIcon;

    if (isExpired) {
      statusText = 'EXPIRED (${daysToExpiry.abs()} days ago)';
      statusColor = expiredRed;
      statusIcon = Icons.dangerous_outlined;
    } else {
      final months = (daysToExpiry / 30).floor();
      final days = daysToExpiry % 30;

      String timeRemaining;
      if (months > 0) {
        timeRemaining = '$months month${months > 1 ? 's' : ''}';
        if (days > 0) timeRemaining += ' and $days days';
      } else {
        timeRemaining = '$days days';
      }

      statusText = 'EXPIRING IN $timeRemaining';
      statusColor = nearExpiryOrange;
      statusIcon = Icons.timer_outlined;
    }

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: statusColor, width: 2.0),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(
          statusIcon,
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
            // Original subtitle text (Company, Batch, Expiry Date)
            Text(
              '${medicine['company'] ?? 'N/A Company'} | Batch: ${medicine['batchNo'] ?? 'N/A'}',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8), // Spacing between info and status

            // Status Chip (The part that was on the right)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Display the formatted Expiry Date prominently
                Text(
                  'EXP: ${DateFormat('MMM yyyy').format(expiryDate)}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.black87),
                ),

                // Status Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    // Only show the main status message in the chip
                    isExpired ? 'EXPIRED' : 'NEAR EXPIRY',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            // Show the full status text (e.g., "Expiring in 2 months and 5 days") below the chip
            // This uses the remaining space and provides the most detail.
            if (daysToExpiry >= 0)
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  statusText,
                  style: TextStyle(fontSize: 12, color: statusColor, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        // 1. Trailing is removed or set to null
        trailing: null,
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Action: Handle ${isExpired ? 'Expired' : 'Near Expiry'} item: ${medicine['name']}'),
              backgroundColor: statusColor,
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
          title: const Text('Near Expiry & Expired', style: TextStyle(color: Colors.white)),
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
        title: const Text('Near Expiry & Expired', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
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
              // Updated header to reflect 90 days / 3 months
              "Items Expiring within 90 Days (3 Months) or Already Expired",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: primaryTeal,
              ),
            ),
            const SizedBox(height: 10),

            // Search Bar
            _buildSearchBar(),

            // List View of Critical Items (StreamBuilder)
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
                  final nearExpiryDocs = _filterNearExpiry(snapshot.data!.docs);

                  if (nearExpiryDocs.isEmpty) {
                    return Center(
                      child: Text(
                        _searchQuery.isEmpty
                            ? 'No medicines are expiring soon (within 90 days) or have expired. Inventory is clean!'
                            : 'No critical expiry items found matching "$_searchQuery".',
                        style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: nearExpiryDocs.length,
                    itemBuilder: (context, index) {
                      return _buildMedicineTile(nearExpiryDocs[index]);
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