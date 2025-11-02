import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ViewMedicineScreen extends StatefulWidget {
  const ViewMedicineScreen({super.key});

  @override
  State<ViewMedicineScreen> createState() => _ViewMedicineScreenState();
}

class _ViewMedicineScreenState extends State<ViewMedicineScreen> {
  final Color primaryTeal = const Color(0xFF00A389);
  final Color accentLightMint = const Color(0xFFE0F7FA);

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _userId = '';
  final String _appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');

  @override
  void initState() {
    super.initState();
    _userId = _auth.currentUser?.uid ?? '';
  }

  // 🔍 Search Bar
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 20),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
        decoration: InputDecoration(
          labelText: 'Search Medicine (ID, Name, or Batch No.)',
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

  // 🧠 Firestore Stream
  Stream<QuerySnapshot<Map<String, dynamic>>> _medicineStream() {
    // Ensure the stream only runs if _userId is available
    if (_userId.isEmpty) {
      return const Stream.empty();
    }

    return _firestore
        .collection('artifacts')
        .doc(_appId)
        .collection('users')
        .doc(_userId)
        .collection('inventory')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // 🔢 Helper: Extract quantity safely
  int getQuantity(Map<String, dynamic> data) {
    // CRITICAL FIX: Use the 'totalStockInUnits' field defined in AddMedicineScreen
    final dynamic qty = data['totalStockInUnits'];

    if (qty == null) return 0;
    if (qty is int) return qty;
    if (qty is double) return qty.toInt();
    if (qty is String) return int.tryParse(qty) ?? 0;
    return 0;
  }

  // 💰 Helper: Extract and format price safely (NEW)
  String formatPrice(dynamic value) {
    double price = 0.0;
    if (value is num) {
      price = value.toDouble();
    } else if (value is String) {
      price = double.tryParse(value) ?? 0.0;
    }
    return '₹${price.toStringAsFixed(2)}';
  }

  // 📅 Helper: Format date
  String formatDate(dynamic value) {
    if (value == null) return '';
    if (value is Timestamp) {
      final date = value.toDate();
      // Format as DD-MM-YYYY
      return "${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}";
    }
    return value.toString();
  }

  // 🚨 Helper: Check near expiry (≤ 90 days)
  bool isNearExpiry(dynamic expiryDate) {
    if (expiryDate is Timestamp) {
      final date = expiryDate.toDate();
      final now = DateTime.now();
      final diff = date.difference(now).inDays;
      // Near expiry is between 0 and 90 days (inclusive)
      return diff <= 90 && diff >= 0;
    }
    return false;
  }

  // 🚨 Helper: Check low stock (<20)
  bool isLowStock(int quantity) => quantity < 20;

  // 🧾 Data Table Builder
  Widget _buildMedicineDataTable(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final filteredDocs = docs.where((doc) {
      final data = doc.data();
      final id = (data['medicineId'] ?? '').toString().toLowerCase();
      final name = (data['name'] ?? '').toString().toLowerCase();
      final batch = (data['batchNo'] ?? '').toString().toLowerCase();
      return id.contains(_searchQuery) || name.contains(_searchQuery) || batch.contains(_searchQuery);
    }).toList();

    if (filteredDocs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(30.0),
          child: Text(
            _searchQuery.isEmpty ? 'No medicines found.' : 'No results for "$_searchQuery"',
            style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 25,
        headingRowColor: MaterialStateProperty.resolveWith((states) => primaryTeal.withOpacity(0.1)),
        columns: const [
          DataColumn(label: Text('ID', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Name', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Company', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Batch', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Expiry', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Quantity (Units)', style: TextStyle(fontWeight: FontWeight.bold))),
          // 💰 NEW PRICE COLUMNS ADDED HERE
          DataColumn(label: Text('MRP (Unit)', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('P. Rate (Box)', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('S. Price (Strip)', style: TextStyle(fontWeight: FontWeight.bold))),
        ],
        rows: filteredDocs.map((doc) {
          final data = doc.data();
          final quantity = getQuantity(data);
          final nearExpiry = isNearExpiry(data['expiryDate']);
          final lowStock = isLowStock(quantity);

          return DataRow(
            color: MaterialStateProperty.resolveWith<Color?>((states) {
              if (nearExpiry) return Colors.orange.withOpacity(0.2);
              if (lowStock) return Colors.red.withOpacity(0.2);
              return null;
            }),
            cells: [
              DataCell(Text(data['medicineId'] ?? '')),
              DataCell(Text(data['name'] ?? '')),
              DataCell(Text(data['company'] ?? '')),
              DataCell(Text(data['batchNo'] ?? '')),
              DataCell(Text(formatDate(data['expiryDate']))),
              DataCell(Text(quantity.toString())),
              // 💰 NEW PRICE CELLS ADDED HERE
              DataCell(Text(formatPrice(data['mrpPerUnit']))),
              DataCell(Text(formatPrice(data['purchaseRatePerBox']))),
              DataCell(Text(formatPrice(data['sellingPricePerStrip']))),
            ],
          );
        }).toList(),
      ),
    );
  }

  // 🧱 Main Widget
  @override
  Widget build(BuildContext context) {
    if (_userId.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('View Medicines', style: TextStyle(color: Colors.white)),
          backgroundColor: primaryTeal,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: const Center(
          child: Text('User not authenticated. Please log in.', style: TextStyle(fontSize: 16)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('View Medicines', style: TextStyle(color: Colors.white)),
        backgroundColor: primaryTeal,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        child: Column(
          children: [
            _buildSearchBar(),
            // Added a legend for clarity on the colors
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildLegendItem(Colors.red.withOpacity(0.2), 'Low Stock (<20)'),
                  _buildLegendItem(Colors.orange.withOpacity(0.2), 'Near Expiry (≤90 Days)'),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _medicineStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        "Error loading data: ${snapshot.error}",
                        style: const TextStyle(color: Colors.red),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text('No medicines available in your inventory.'));
                  }
                  return _buildMedicineDataTable(snapshot.data!.docs);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper for Legend
  Widget _buildLegendItem(Color color, String text) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          color: color,
          margin: const EdgeInsets.only(right: 5),
        ),
        Text(text, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
      ],
    );
  }
}