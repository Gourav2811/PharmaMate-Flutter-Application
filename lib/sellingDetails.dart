import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SellingDetailsScreen extends StatefulWidget {
  const SellingDetailsScreen({super.key});

  @override
  State<SellingDetailsScreen> createState() => _SellingDetailsScreenState();
}

class _SellingDetailsScreenState extends State<SellingDetailsScreen> {
  // 🎨 Color Palette
  final Color primaryTeal = const Color(0xFF00A389);
  final Color accentLightMint = const Color(0xFFE0F7FA);

  // FIX: Redefine profitGreen using a MaterialColor shade so that .shade700 can be accessed if needed.
  // For the profit display, we'll use a standard, solid green shade.
  final Color profitGreen = Colors.green.shade600;

  // 🚀 Firebase Instances 🚀
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');
  String _userId = '';

  // --- Date Filtering State ---
  String _selectedPeriod = 'Today';
  late DateTime _startDate;
  late DateTime _endDate;

  // Placeholder for data retrieved from Firestore
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _allSalesDocs = [];

  // 1. Firestore Stream for Sales
  Stream<QuerySnapshot<Map<String, dynamic>>> _salesStream() {
    if (_userId.isEmpty || _userId == 'unknown_user') {
      return const Stream.empty();
    }
    return _firestore
        .collection('artifacts')
        .doc(_appId)
        .collection('users')
        .doc(_userId)
        .collection('sales')
        .orderBy('dateTime', descending: true)
        .snapshots();
  }

  // 2. Logic to filter documents based on the date range
  List<QueryDocumentSnapshot<Map<String, dynamic>>> get _filteredTransactions {
    return _allSalesDocs.where((doc) {
      final txnData = doc.data();
      // Ensure 'dateTime' exists and is a Timestamp before converting
      final Timestamp? timestamp = txnData['dateTime'] as Timestamp?;
      if (timestamp == null) return false;

      final txnDate = timestamp.toDate();

      // Start of the day (00:00:00) of the selected start date
      final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
      // End of the day (23:59:59) of the selected end date
      final end = DateTime(_endDate.year, _endDate.month, _endDate.day).add(const Duration(hours: 23, minutes: 59, seconds: 59));

      return txnDate.isAfter(start.subtract(const Duration(milliseconds: 1))) && txnDate.isBefore(end);
    }).toList();
  }

  // 3. Calculation Getters updated to use filtered data from Firestore documents

  double get _totalSellingPrice {
    return _filteredTransactions.fold(0.0, (sum, doc) => sum + (doc.data()['grandTotal'] as double? ?? 0.0));
  }

  double get _totalRate {
    return _filteredTransactions.fold(0.0, (sum, doc) {
      final items = (doc.data()['cartItems'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

      // Mocking Rate calculation (80% of unitPrice) since actual cost price might not be stored
      final transactionRate = items.fold(0.0, (itemSum, item) {
        final unitPrice = item['unitPrice'] as double? ?? 0.0;
        final quantity = item['quantitySold'] as int? ?? 0;
        const mockCostMultiplier = 0.8;
        return itemSum + (unitPrice * mockCostMultiplier * quantity);
      });
      return sum + transactionRate;
    });
  }

  double get _totalMrp {
    // Mocking MRP as the total selling price from items
    return _filteredTransactions.fold(0.0, (sum, doc) {
      final items = (doc.data()['cartItems'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      final transactionMrp = items.fold(0.0, (itemSum, item) {
        final unitPrice = item['unitPrice'] as double? ?? 0.0;
        final quantity = item['quantitySold'] as int? ?? 0;
        // In a real app, this should be item['mrp'] * quantity
        return itemSum + (unitPrice * quantity);
      });
      return sum + transactionMrp;
    });
  }

  double get _netProfit => _totalSellingPrice - _totalRate;

  // --- Date Range Selection Logic ---

  @override
  void initState() {
    super.initState();
    // Get user ID after Firebase initializes
    _userId = _auth.currentUser?.uid ?? 'unknown_user';
    // Initialize date range on startup
    _updateDateRange('Today');
  }

  void _updateDateRange(String period) {
    final now = DateTime.now();
    DateTime newStartDate = now;
    DateTime newEndDate = now;

    switch (period) {
      case 'Today':
        newStartDate = DateTime(now.year, now.month, now.day);
        newEndDate = now;
        break;
      case 'Last 7 Days':
        newStartDate = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
        newEndDate = now;
        break;
      case 'This Month':
        newStartDate = DateTime(now.year, now.month, 1);
        newEndDate = now;
        break;
      case 'This Year':
        newStartDate = DateTime(now.year, 1, 1);
        newEndDate = now;
        break;
      case 'Custom':
        newStartDate = _startDate;
        newEndDate = _endDate;
        break;
    }

    setState(() {
      _selectedPeriod = period;
      _startDate = newStartDate;
      _endDate = newEndDate;
    });
  }

  Future<void> _selectCustomDateRange(BuildContext context) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: primaryTeal,
            colorScheme: ColorScheme.light(primary: primaryTeal, onPrimary: Colors.white),
            buttonTheme: const ButtonThemeData(textTheme: ButtonTextTheme.primary),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedPeriod = 'Custom';
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  // --- Helper Widgets ---

  Widget _buildFilterButton(String title) {
    final bool isSelected = _selectedPeriod == title;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: OutlinedButton(
        onPressed: () {
          if (title == 'Custom') {
            _selectCustomDateRange(context);
          } else {
            _updateDateRange(title);
          }
        },
        style: OutlinedButton.styleFrom(
          backgroundColor: isSelected ? primaryTeal : accentLightMint,
          side: BorderSide(color: isSelected ? primaryTeal : primaryTeal.withOpacity(0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : primaryTeal,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String title, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 15, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  // --- Transaction Detail Tile (Updated for Firestore Data) ---
  Widget _buildTransactionTile(Map<String, dynamic> txnData) {
    final items = (txnData['cartItems'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final totalSelling = txnData['grandTotal'] as double? ?? 0.0;

    final totalRate = items.fold(0.0, (sum, item) {
      final unitPrice = item['unitPrice'] as double? ?? 0.0;
      final quantity = item['quantitySold'] as int? ?? 0;
      const mockCostMultiplier = 0.8;
      return sum + (unitPrice * mockCostMultiplier * quantity);
    });

    final profit = totalSelling - totalRate;
    final txnDate = (txnData['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now();

    return Card(
      margin: const EdgeInsets.only(bottom: 8.0),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
        leading: CircleAvatar(
          backgroundColor: accentLightMint,
          child: Icon(Icons.receipt_long, color: primaryTeal),
        ),
        title: Text(
          txnData['customerName'] ?? 'Unknown Customer',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          'Bill #${txnData['transactionId'] ?? 'N/A'} | ${DateFormat('hh:mm a, dd/MM').format(txnDate)}',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '₹${totalSelling.toStringAsFixed(2)}',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: primaryTeal),
            ),
            Text(
              'Profit: ₹${profit.toStringAsFixed(2)}',
              style: TextStyle(fontSize: 12, color: profit >= 0 ? profitGreen : Colors.red),
            ),
          ],
        ),
        children: [
          const Divider(height: 1, indent: 16, endIndent: 16),
          // Detailed Item List
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 4.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Items Sold:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 5),
                // Item Header Row
                Row(
                  children: const [
                    Expanded(flex: 3, child: Text('Item Name', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                    Expanded(flex: 1, child: Text('Qty', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                    Expanded(flex: 2, child: Text('Profit', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                  ],
                ),
                const Divider(height: 5),
                // Individual Item Rows
                ...items.map((item) {
                  final quantity = item['quantitySold'] as int? ?? 0;
                  final unitPrice = item['unitPrice'] as double? ?? 0.0;
                  const mockCostMultiplier = 0.8;
                  final itemTotalSelling = unitPrice * quantity;
                  final itemTotalRate = unitPrice * mockCostMultiplier * quantity;
                  final itemProfit = itemTotalSelling - itemTotalRate;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2.0),
                    child: Row(
                      children: [
                        Expanded(flex: 3, child: Text(item['name'] ?? 'N/A', style: TextStyle(color: Colors.grey.shade800, fontSize: 13))),
                        Expanded(flex: 1, child: Text(quantity.toString(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13))),
                        Expanded(
                          flex: 2,
                          child: Tooltip(
                            message: 'Selling: ₹${itemTotalSelling.toStringAsFixed(2)}\nCost: ₹${itemTotalRate.toStringAsFixed(2)}',
                            child: Text(
                              '₹${itemProfit.toStringAsFixed(2)}',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  // FIX APPLIED: Use profitGreen directly or Colors.red.
                                  color: itemProfit >= 0 ? profitGreen : Colors.red.shade700
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ],
            ),
          ),
          const Divider(height: 10, indent: 16, endIndent: 16),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String formattedStartDate = DateFormat('dd MMM').format(_startDate);
    final String formattedEndDate = DateFormat('dd MMM yyyy').format(_endDate);

    String dateDisplay;
    if (_selectedPeriod == 'Today') {
      dateDisplay = 'Today: ${DateFormat('dd MMM yyyy').format(_startDate)}';
    } else if (_selectedPeriod == 'Custom') {
      dateDisplay = 'Custom: $formattedStartDate - $formattedEndDate';
    } else {
      dateDisplay = '$_selectedPeriod: $formattedStartDate - $formattedEndDate';
    }

    return Scaffold(
      backgroundColor: accentLightMint.withOpacity(0.3),
      appBar: AppBar(
        title: const Text('Sales Reporting & Profit Analysis'),
        backgroundColor: primaryTeal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- 1. Filter Section ---
          Padding(
            padding: const EdgeInsets.only(top: 16.0, bottom: 8.0, left: 16.0, right: 16.0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterButton('Today'),
                  _buildFilterButton('Last 7 Days'),
                  _buildFilterButton('This Month'),
                  _buildFilterButton('This Year'),
                  _buildFilterButton('Custom'),
                ],
              ),
            ),
          ),

          // --- 2. Current Range Display ---
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'Data for: **$dateDisplay**',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: primaryTeal),
            ),
          ),

          // --- 3. Firestore Stream Builder ---
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _salesStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error fetching sales data: ${snapshot.error}'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Text(
                      'No sales records found in your store.',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                    ),
                  );
                }

                // Update the state with all retrieved documents
                _allSalesDocs = snapshot.data!.docs;
                final filteredTxns = _filteredTransactions;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Financial Summary (Built inside StreamBuilder for live updates)
                    Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16.0),
                      elevation: 4,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Financial Summary', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                            const Divider(height: 15),
                            _buildSummaryItem(
                              'Total Selling Price (Revenue)',
                              '₹${_totalSellingPrice.toStringAsFixed(2)}',
                              primaryTeal,
                            ),
                            _buildSummaryItem(
                              'Total MRP Value (Approx)',
                              '₹${_totalMrp.toStringAsFixed(2)}',
                              Colors.blueGrey,
                            ),
                            _buildSummaryItem(
                              'Total Rate (Cost Price - Mocked)',
                              '₹${_totalRate.toStringAsFixed(2)}',
                              Colors.orange,
                            ),
                            const Divider(height: 15, thickness: 1.5),
                            _buildSummaryItem(
                              '**NET PROFIT (Mocked)**',
                              '₹${_netProfit.toStringAsFixed(2)}',
                              _netProfit >= 0 ? profitGreen : Colors.red,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Detailed Transactions List
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                      child: Text(
                        'Transaction History (**${filteredTxns.length}** records)',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryTeal),
                      ),
                    ),

                    Expanded(
                      child: filteredTxns.isEmpty
                          ? Center(
                        child: Text(
                          'No sales recorded in the selected period.',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                        ),
                      )
                          : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        itemCount: filteredTxns.length,
                        itemBuilder: (context, index) {
                          // Pass the data map of the document to the tile builder
                          return _buildTransactionTile(filteredTxns[index].data());
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}