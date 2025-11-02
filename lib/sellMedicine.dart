import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// 1. New Imports for PDF and Sharing
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'pdf_utils.dart'; // Import the new file

class SellMedicineScreen extends StatefulWidget {
  final String pharmacyName;
  final String pharmacistName;

  const SellMedicineScreen({
    super.key,
    required this.pharmacyName,
    required this.pharmacistName,
  });

  @override
  State<SellMedicineScreen> createState() => _SellMedicineScreenState();
}

class _SellMedicineScreenState extends State<SellMedicineScreen> {
  // 🎨 Color Palette
  final Color primaryTeal = const Color(0xFF00A389);
  final Color accentLightMint = const Color(0xFFE0F7FA);
  final Color whiteBg = Colors.white;
  final Color nearExpiryOrange = const Color(0xFFFF9800);

  // 🚀 Firebase Instances 🚀
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');
  String _userId = '';

  // --- Pharmacist & Store Info ---
  final String _pharmacyAddress = '123 Health Ave, Cityville, 12345'; // Kept as placeholder
  final String _pharmacyPhone = '(555) 123-4567'; // Kept as placeholder

  // --- Controllers & State ---
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerPhoneController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _discountController = TextEditingController(text: '0');
  String _searchQuery = '';

  bool _isSaleComplete = false;
  bool _isProcessingSale = false;
  String _transactionId = '';
  String _saleDateTime = '';

  List<Map<String, dynamic>> _cartItems = [];

  // --- File Path Storage (to share again) ---
  File? _lastGeneratedPdf;

  @override
  void initState() {
    super.initState();
    _userId = _auth.currentUser?.uid ?? 'unknown_user';
    _discountController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _searchController.dispose();
    _discountController.removeListener(() => setState(() {}));
    _discountController.dispose();
    super.dispose();
  }

  // 🧠 Firestore Stream for Search
  Stream<QuerySnapshot<Map<String, dynamic>>> _medicineSearchStream() {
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

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterMedicines(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    if (_searchQuery.isEmpty) {
      return [];
    }
    final query = _searchQuery.toLowerCase();
    return docs.where((doc) {
      final data = doc.data();
      final stock = data['totalStockInUnits'] ?? 0;
      if (stock <= 0) return false;

      final id = (data['medicineId'] ?? '').toString().toLowerCase();
      final name = (data['name'] ?? '').toString().toLowerCase();
      final company = (data['company'] ?? '').toString().toLowerCase();

      return id.contains(query) || name.contains(query) || company.contains(query);
    }).toList();
  }

  // --- Calculation Logic (Includes rounding fixes) ---
  double get _subtotal {
    final double sum = _cartItems.fold(0.0, (currentSum, item) {
      final itemTotal = (item['price'] as double) * (item['quantity'] as int);
      return currentSum + itemTotal;
    });

    return (sum * 100).round() / 100;
  }

  double get _discountAmount {
    final discountPercent = double.tryParse(_discountController.text) ?? 0.0;
    final double amount = _subtotal * (discountPercent / 100);

    return (amount * 100).round() / 100;
  }

  double get _grandTotal {
    final double total = _subtotal - _discountAmount;

    return (total * 100).round() / 100;
  }

  // --- Checkout and Receipt Logic (UPDATED) ---

  Future<void> _processSale() async {
    if (_cartItems.isEmpty) {
      _showSnackBar('The cart is empty! Add items to proceed.', Colors.red);
      return;
    }
    if (_customerNameController.text.isEmpty || _customerPhoneController.text.isEmpty) {
      _showSnackBar('Please enter customer name and phone number.', Colors.orange);
      return;
    }

    setState(() {
      _isProcessingSale = true;
    });

    final now = DateTime.now();
    _transactionId = 'TX-${now.millisecondsSinceEpoch.toString().substring(7)}';
    _saleDateTime = DateFormat('dd MMM yyyy, hh:mm a').format(now);

    final finalSubtotal = _subtotal;
    final finalDiscountAmount = _discountAmount;
    final finalGrandTotal = _grandTotal;
    final double finalDiscountPercent = double.tryParse(_discountController.text) ?? 0.0;

    // 1. Prepare Transaction Data (Include all necessary info for PDF)
    final transactionData = {
      'transactionId': _transactionId,
      'dateTime': now,
      'saleDateTime': _saleDateTime, // Formatted for PDF
      'pharmacistId': _userId,
      'pharmacistName': widget.pharmacistName,
      'pharmacyName': widget.pharmacyName, // Added for PDF
      'customerName': _customerNameController.text.trim(),
      'customerPhone': _customerPhoneController.text.trim(),
      'cartItems': _cartItems.map((item) => {
        'docId': item['docId'],
        'medicineId': item['id'],
        'name': item['name'],
        'unitPrice': item['price'],
        'quantitySold': item['quantity'],
        'totalPrice': (((item['price'] as double) * (item['quantity'] as int)) * 100).round() / 100,
      }).toList(),
      'subtotal': finalSubtotal,
      'discountPercent': finalDiscountPercent,
      'discountAmount': finalDiscountAmount,
      'grandTotal': finalGrandTotal,
    };

    // 2. Run Batched Write
    final batch = _firestore.batch();
    bool inventoryUpdatedSuccessfully = true;

    // A. Update inventory stock
    for (var item in _cartItems) {
      final docRef = _firestore
          .collection('artifacts').doc(_appId)
          .collection('users').doc(_userId)
          .collection('inventory').doc(item['docId']);

      final newStock = (item['stock'] as int) - (item['quantity'] as int);

      if (newStock < 0) {
        inventoryUpdatedSuccessfully = false;
        break;
      }

      batch.update(docRef, {
        'totalStockInUnits': newStock,
        'boxesAvailable': (newStock / ((item['stripsPerBox'] ?? 1) * (item['unitsPerStrip'] ?? 1))).floor(),
      });
    }

    // B. Record the Sale
    final salesDocRef = _firestore
        .collection('artifacts').doc(_appId)
        .collection('users').doc(_userId)
        .collection('sales').doc(_transactionId);

    batch.set(salesDocRef, transactionData);

    if (inventoryUpdatedSuccessfully) {
      try {
        await batch.commit();

        setState(() {
          _isSaleComplete = true;
          _isProcessingSale = false;
        });

        // 3. Generate and Share Bill
        await _generateAndSendBill(transactionData);

      } on FirebaseException catch (e) {
        _showSnackBar('Sale Failed: ${e.message}', Colors.redAccent);
        setState(() => _isProcessingSale = false);
      } catch (e) {
        _showSnackBar('An unknown error occurred during sale processing: ${e.toString()}', Colors.redAccent);
        setState(() => _isProcessingSale = false);
      }
    } else {
      _showSnackBar('Inventory check failed during batch write. Sale cancelled.', Colors.red);
      setState(() => _isProcessingSale = false);
    }
  }

  // --- Actual PDF Generation and Sharing Logic ---
  Future<void> _generateAndSendBill(Map<String, dynamic> transactionData) async {
    _showSnackBar('Generating PDF receipt...', primaryTeal);

    try {
      // 1. Generate and Save PDF using the utility function
      final File pdfFile = await generateInvoicePdf(transactionData);

      setState(() {
        _lastGeneratedPdf = pdfFile; // Save the file reference for re-share
      });

      _showSnackBar('PDF Receipt generated successfully. Opening share sheet...', primaryTeal);

      // 2. Open the Share Sheet to send the file via WhatsApp/Email/etc.
      final XFile fileToShare = XFile(pdfFile.path);

      await Share.shareXFiles(
        [fileToShare],
        text: 'Hello ${transactionData['customerName']}, here is your bill (ID: ${transactionData['transactionId']}) from ${widget.pharmacyName}.',
      );

    } catch (e) {
      _showSnackBar('Error generating or sharing bill: Please ensure the required packages (pdf, path_provider, share_plus) are installed. Error: ${e.toString()}', Colors.redAccent, duration: 8);
    }
  }

  // --- Re-Share Logic for the Receipt View ---
  void _reShareReceipt() async {
    if (_lastGeneratedPdf != null && await _lastGeneratedPdf!.exists()) {
      _showSnackBar('Re-sharing receipt...', primaryTeal);
      final XFile fileToShare = XFile(_lastGeneratedPdf!.path);

      await Share.shareXFiles(
        [fileToShare],
        text: 'Re-sent bill (ID: $_transactionId) from ${widget.pharmacyName}.',
      );
    } else {
      _showSnackBar('No receipt file found. Please re-generate.', Colors.orange);
      // Optional: Trigger re-generation using stored transaction data if available
    }
  }


  void _startNewSale() {
    setState(() {
      _isSaleComplete = false;
      _cartItems = [];
      _customerNameController.clear();
      _customerPhoneController.clear();
      _discountController.text = '0';
      _searchController.clear();
      _searchQuery = '';
      _lastGeneratedPdf = null;
    });
  }

  void _showSnackBar(String message, Color color, {int duration = 4}) {
    if(mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          duration: Duration(seconds: duration),
        ),
      );
    }
  }


  // --- Cart Management ---
  void _addItemToCart(QueryDocumentSnapshot<Map<String, dynamic>> medicineDoc) {
    final medicine = medicineDoc.data();
    final docId = medicineDoc.id;
    final id = medicine['medicineId'];

    // Using the correct key 'mrpPerUnit'
    final dynamic mrpValue = medicine['mrpPerUnit'];
    double price = 0.0;

    if (mrpValue is num) {
      price = mrpValue.toDouble();
    } else if (mrpValue is String) {
      price = double.tryParse(mrpValue) ?? 0.0;
    }

    final stock = medicine['totalStockInUnits'] ?? 0;
    final stripsPerBox = medicine['stripsPerBox'] ?? 1;
    final unitsPerStrip = medicine['unitsPerStrip'] ?? 1;


    final existingIndex = _cartItems.indexWhere((item) => item['docId'] == docId);

    if (existingIndex != -1) {
      _updateItemQuantity(existingIndex, _cartItems[existingIndex]['quantity'] + 1);
    } else {
      setState(() {
        _cartItems.add({
          'docId': docId,
          'id': id,
          'name': medicine['name'],
          'price': price,
          'stock': stock,
          'stripsPerBox': stripsPerBox,
          'unitsPerStrip': unitsPerStrip,
          'quantity': 1,
        });
      });
    }
    _searchController.clear();
    setState(() { _searchQuery = ''; });
  }

  void _updateItemQuantity(int index, int newQuantity) {
    if (newQuantity <= 0) {
      _removeItemFromCart(index);
      return;
    }
    if (newQuantity > _cartItems[index]['stock']) {
      _showSnackBar(
          'Cannot sell more than ${_cartItems[index]['stock']} units of ${_cartItems[index]['name']}!',
          Colors.orange
      );
      return;
    }

    setState(() {
      _cartItems[index]['quantity'] = newQuantity;
    });
  }

  void _removeItemFromCart(int index) {
    setState(() {
      _cartItems.removeAt(index);
    });
  }

  // --- BUILD METHODS (No functional change) ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: accentLightMint.withOpacity(0.3),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sell Medicine - POS', style: TextStyle(color: whiteBg, fontWeight: FontWeight.bold)),
            Text('${widget.pharmacyName} | Pharmacist: ${widget.pharmacistName}', style: TextStyle(color: whiteBg.withOpacity(0.8), fontSize: 12)),
          ],
        ),
        backgroundColor: primaryTeal,
        iconTheme: IconThemeData(color: whiteBg),
        elevation: 4,
        actions: [
          if (_isSaleComplete)
            IconButton(
              icon: Icon(Icons.close),
              tooltip: 'Start New Sale',
              onPressed: _startNewSale,
            ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (_isSaleComplete) {
            return Center(child: _buildReceiptView());
          }

          if (constraints.maxWidth > 800) {
            return Row(
              children: [
                Expanded(flex: 3, child: _buildBillSummaryPane(context)),
                VerticalDivider(width: 1, color: primaryTeal),
                Expanded(flex: 2, child: _buildSearchPane(context)),
              ],
            );
          } else {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildSearchPane(context, isNarrow: true),
                  const SizedBox(height: 20),
                  _buildBillSummaryPane(context, isNarrow: true),
                ],
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildBillSummaryPane(BuildContext context, {bool isNarrow = false}) {
    final double listMaxHeight = MediaQuery.of(context).size.height * 0.4;

    return Container(
      padding: const EdgeInsets.all(25.0),
      decoration: BoxDecoration(
        color: whiteBg,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      child: Column(
        children: [
          Text('Customer Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryTeal)),
          const Divider(height: 20),
          _buildTextField('Customer Name', _customerNameController, Icons.person_outline),
          const SizedBox(height: 10),
          _buildTextField('Phone Number', _customerPhoneController, Icons.phone_outlined, TextInputType.phone),
          const SizedBox(height: 25),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Items in Cart (${_cartItems.length})', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryTeal)),
              Text('Subtotal: ₹${_subtotal.toStringAsFixed(2)}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: primaryTeal)),
            ],
          ),
          const Divider(height: 15),

          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: isNarrow ? listMaxHeight : double.infinity,
            ),
            child: _cartItems.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20.0),
                child: Text('No items added. Search and select medicine.', style: TextStyle(color: Colors.grey.shade600)),
              ),
            )
                : ListView.builder(
              itemCount: _cartItems.length,
              shrinkWrap: true,
              physics: isNarrow ? const NeverScrollableScrollPhysics() : const AlwaysScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                final item = _cartItems[index];
                return _buildCartItemTile(item, index);
              },
            ),
          ),
          const Divider(height: 25),

          _buildCalculationRow('Subtotal', _subtotal),
          _buildDiscountRow(),
          const Divider(color: Colors.black, thickness: 1.5, height: 10),
          _buildCalculationRow('GRAND TOTAL', _grandTotal, isTotal: true),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton.icon(
              onPressed: _isProcessingSale ? null : _processSale,
              icon: _isProcessingSale
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                  : const Icon(Icons.receipt_long, color: Colors.white),
              label: Text(
                  _isProcessingSale ? 'PROCESSING SALE...' : 'GENERATE BILL & COMPLETE SALE',
                  style: const TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryTeal,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 8,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchPane(BuildContext context, {bool isNarrow = false}) {
    final double listMaxHeight = MediaQuery.of(context).size.height * 0.5;

    return Container(
      padding: const EdgeInsets.all(25.0),
      color: accentLightMint.withOpacity(0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Search Medicine', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: primaryTeal)),
          const SizedBox(height: 10),

          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            decoration: InputDecoration(
              labelText: 'Search by Name, ID, or Company',
              labelStyle: TextStyle(color: primaryTeal),
              prefixIcon: Icon(Icons.search, color: primaryTeal.withOpacity(0.7)),
              filled: true,
              fillColor: whiteBg,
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
          const SizedBox(height: 20),

          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: isNarrow ? listMaxHeight : double.infinity,
            ),
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _medicineSearchStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(child: Text('Inventory is empty.', style: TextStyle(color: Colors.grey.shade400)));
                }

                final filteredList = _filterMedicines(snapshot.data!.docs);

                if (filteredList.isEmpty && _searchQuery.isNotEmpty) {
                  return Center(child: Text('No medicine found for "$_searchQuery".', style: TextStyle(color: Colors.grey.shade600)));
                }
                if (_searchQuery.isEmpty) {
                  if (snapshot.connectionState != ConnectionState.active) {
                    return Center(child: Text('Start typing to search inventory.', style: TextStyle(color: Colors.grey.shade400)));
                  }
                  return const SizedBox.shrink();
                }

                return ListView.builder(
                  itemCount: filteredList.length,
                  shrinkWrap: true,
                  physics: isNarrow ? const NeverScrollableScrollPhysics() : const AlwaysScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    final doc = filteredList[index];
                    final medicine = doc.data();
                    final stock = medicine['totalStockInUnits'] ?? 0;

                    // Apply robust price retrieval using the correct key 'mrpPerUnit'
                    final dynamic mrpValue = medicine['mrpPerUnit'];
                    double price = 0.0;

                    if (mrpValue is num) {
                      price = mrpValue.toDouble();
                    } else if (mrpValue is String) {
                      price = double.tryParse(mrpValue) ?? 0.0;
                    }

                    final bool isLowStock = stock < 10 && stock > 0;
                    final bool isOutOfStock = stock <= 0;

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      child: ListTile(
                        leading: Icon(Icons.add_shopping_cart, color: isOutOfStock ? Colors.grey : primaryTeal),
                        title: Text(medicine['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${medicine['company'] ?? 'N/A'} | Price: ₹${price.toStringAsFixed(2)}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                                'Stock: $stock',
                                style: TextStyle(
                                    color: isOutOfStock ? Colors.red.shade700 : (isLowStock ? Colors.orange : primaryTeal),
                                    fontWeight: FontWeight.bold
                                )
                            ),
                            if (isOutOfStock)
                              const Text('OUT OF STOCK', style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        onTap: isOutOfStock ? null : () => _addItemToCart(doc),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }


  // --- Receipt View Widget ---
  Widget _buildReceiptView() {
    return Container(
      width: 400,
      padding: const EdgeInsets.all(20.0),
      margin: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: whiteBg,
        border: Border.all(color: primaryTeal, width: 2),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 15)],
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Header
            Text(widget.pharmacyName, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: primaryTeal)),
            Text(_pharmacyAddress, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            Text('Ph: $_pharmacyPhone', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            const Divider(thickness: 1, height: 20, color: Colors.black54),

            // Transaction Info
            _receiptDetailRow('Bill No:', _transactionId),
            _receiptDetailRow('Date:', _saleDateTime),
            _receiptDetailRow('Pharmacist:', widget.pharmacistName.split(' ')[0]),
            const Divider(thickness: 1, height: 20, color: Colors.black54),

            // Item List Header
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Row(
                children: const [
                  Expanded(flex: 3, child: Text('ITEM', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 1, child: Text('QTY', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 1, child: Text('PRICE', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 1, child: Text('TOTAL', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold))),
                ],
              ),
            ),
            const Divider(height: 10, color: Colors.black54),

            // Item List
            ..._cartItems.map((item) {
              final itemTotal = (((item['price'] as double) * (item['quantity'] as int)) * 100).round() / 100;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: Row(
                  children: [
                    Expanded(flex: 3, child: Text(item['name'], style: const TextStyle(fontSize: 13))),
                    Expanded(flex: 1, child: Text(item['quantity'].toString(), textAlign: TextAlign.right, style: const TextStyle(fontSize: 13))),
                    Expanded(flex: 1, child: Text((item['price'] as double).toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(fontSize: 13))),
                    Expanded(flex: 1, child: Text(itemTotal.toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  ],
                ),
              );
            }).toList(),
            const Divider(height: 10, color: Colors.black54),

            // Final Summary
            _receiptSummaryRow('Subtotal:', _subtotal),
            _receiptSummaryRow('Discount (${_discountController.text}%):', -_discountAmount, isDiscount: true),
            const Divider(thickness: 2, height: 10, color: Colors.black),
            _receiptSummaryRow('GRAND TOTAL:', _grandTotal, isTotal: true),
            const Divider(thickness: 1, height: 20, color: Colors.black54),

            // Footer
            const Text('Thank You for your purchase!', style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic)),
            const SizedBox(height: 20),

            // Print/Share Button (Now functional)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _reShareReceipt, // Use the re-share logic
                icon: const Icon(Icons.share, color: Colors.white),
                label: const Text('SHARE/RE-PRINT RECEIPT', style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(backgroundColor: primaryTeal),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _startNewSale,
                icon: Icon(Icons.add_shopping_cart, color: primaryTeal),
                label: Text('START NEW SALE', style: TextStyle(color: primaryTeal)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper Methods (Unchanged)
  Widget _buildTextField(String label, TextEditingController controller, IconData icon, [TextInputType keyboardType = TextInputType.text]) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 16, color: Colors.black87),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
        prefixIcon: Icon(icon, color: primaryTeal.withOpacity(0.7)),
        labelText: label,
        filled: true,
        fillColor: accentLightMint.withOpacity(0.5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: primaryTeal, width: 2.0)),
      ),
    );
  }

  Widget _buildCartItemTile(Map<String, dynamic> item, int index) {
    final itemTotal = (((item['price'] as double) * (item['quantity'] as int)) * 100).round() / 100;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item['name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('₹${(item['price'] as double).toStringAsFixed(2)} / unit', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, size: 20),
                color: Colors.red,
                onPressed: () => _updateItemQuantity(index, item['quantity'] - 1),
              ),
              SizedBox(width: 30, child: Text(item['quantity'].toString(), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold))),
              IconButton(
                icon: const Icon(Icons.add_circle_outline, size: 20),
                color: primaryTeal,
                onPressed: () => _updateItemQuantity(index, item['quantity'] + 1),
              ),
            ],
          ),
          SizedBox(
            width: 70,
            child: Text('₹${itemTotal.toStringAsFixed(2)}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ],
      ),
    );
  }

  Widget _buildCalculationRow(String label, double value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: isTotal ? 20 : 16, fontWeight: isTotal ? FontWeight.bold : FontWeight.w500, color: isTotal ? primaryTeal : Colors.black87)),
          Text('₹${value.toStringAsFixed(2)}', style: TextStyle(fontSize: isTotal ? 20 : 16, fontWeight: isTotal ? FontWeight.bold : FontWeight.w500, color: isTotal ? primaryTeal : Colors.black87)),
        ],
      ),
    );
  }

  Widget _buildDiscountRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Discount (%)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          SizedBox(
            width: 50,
            child: TextFormField(
              controller: _discountController,
              textAlign: TextAlign.right,
              keyboardType: TextInputType.number,
              style: TextStyle(color: primaryTeal, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: UnderlineInputBorder(),
              ),
            ),
          ),
          SizedBox(
            width: 70,
            child: Text('-₹${_discountAmount.toStringAsFixed(2)}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 16, color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _receiptDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _receiptSummaryRow(String label, double value, {bool isTotal = false, bool isDiscount = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: isTotal ? 18 : 14, fontWeight: isTotal ? FontWeight.bold : FontWeight.normal)),
          Text(
            '${isDiscount ? '-' : ''}₹${value.abs().toStringAsFixed(2)}',
            style: TextStyle(fontSize: isTotal ? 18 : 14, fontWeight: isTotal ? FontWeight.bold : FontWeight.normal),
          ),
        ],
      ),
    );
  }
}