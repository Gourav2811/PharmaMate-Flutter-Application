import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart'; // Needed for potential date formatting

class UpdateMedicineScreen extends StatefulWidget {
  // ⚡ The document ID of the medicine to update can be passed here
  // if you navigate from ViewMedicineScreen (optional but good practice)
  final String? initialMedicineDocId;

  const UpdateMedicineScreen({super.key, this.initialMedicineDocId});

  @override
  State<UpdateMedicineScreen> createState() => _UpdateMedicineScreenState();
}

class _UpdateMedicineScreenState extends State<UpdateMedicineScreen> {
  // 🎨 Color Palette (Consistent with Teal Theme)
  final Color primaryTeal = const Color(0xFF00A389); // Main action color
  final Color accentLightMint = const Color(0xFFE0F7FA); // Light background accent
  final Color whiteBg = Colors.white;

  // 🚀 Firebase Instances 🚀
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');
  String _userId = '';

  // --- State and Controllers ---
  // Store the full Firestore document data of the selected medicine
  QueryDocumentSnapshot<Map<String, dynamic>>? _selectedMedicineDoc;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = false;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Controllers for the update form
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _mrpController = TextEditingController();
  final TextEditingController _sellingPriceController = TextEditingController();
  final TextEditingController _boxesController = TextEditingController();

  // New Controllers required for accurate update (based on AddMedicineScreen)
  final TextEditingController _stripsInBoxController = TextEditingController();
  final TextEditingController _tabletsInStripController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _idController = TextEditingController();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _batchNoController = TextEditingController();

  // --- Initialization ---
  @override
  void initState() {
    super.initState();
    _userId = _auth.currentUser?.uid ?? 'unknown_user';
    if (widget.initialMedicineDocId != null) {
      // Logic to fetch medicine by initialMedicineDocId if implemented
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _nameController.dispose();
    _mrpController.dispose();
    _sellingPriceController.dispose();
    _boxesController.dispose();
    _stripsInBoxController.dispose();
    _tabletsInStripController.dispose();
    _rateController.dispose();
    _idController.dispose();
    _companyController.dispose();
    _batchNoController.dispose();
    super.dispose();
  }

  // 🧠 Firestore Stream for Search (Fetches all medicine documents)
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

  // --- Select Medicine for Update ---
  void _selectMedicine(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    setState(() {
      _selectedMedicineDoc = doc;

      // Pre-fill controllers with selected data
      _idController.text = data['medicineId'] ?? '';
      _nameController.text = data['name'] ?? '';
      _companyController.text = data['company'] ?? '';
      _batchNoController.text = data['batchNo'] ?? '';

      _rateController.text = (data['purchaseRatePerBox'] ?? 0.0).toString();
      _mrpController.text = (data['mrpPerUnit'] ?? 0.0).toString();
      _sellingPriceController.text = (data['sellingPricePerStrip'] ?? 0.0).toString();

      _boxesController.text = (data['boxesAvailable'] ?? 0).toString();
      _stripsInBoxController.text = (data['stripsPerBox'] ?? 0).toString();
      _tabletsInStripController.text = (data['unitsPerStrip'] ?? 0).toString();

      _searchController.clear();
      _searchQuery = '';
    });
  }

  // --- Update Action ---
  void _updateMedicine() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please correct the errors in the form.'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    if (_selectedMedicineDoc == null) return;

    setState(() => _isLoading = true);

    // --- 1. Recalculate Total Stock ---
    final int boxes = int.tryParse(_boxesController.text) ?? 0;
    final int stripsInBox = int.tryParse(_stripsInBoxController.text) ?? 0;
    final int tabletsInStrip = int.tryParse(_tabletsInStripController.text) ?? 0;

    // Total Stock (in tablets/units)
    final int totalStockInUnits = boxes * stripsInBox * tabletsInStrip;

    // --- 2. Prepare Data Map for Update ---
    final medicineUpdateData = {
      // Basic Details (read-only in this form, but included for completeness)
      'medicineId': _idController.text.trim(),
      'name': _nameController.text.trim(),
      'company': _companyController.text.trim(),
      'batchNo': _batchNoController.text.trim(),

      // Pricing
      'purchaseRatePerBox': double.tryParse(_rateController.text) ?? 0.0,
      'mrpPerUnit': double.tryParse(_mrpController.text) ?? 0.0,
      'sellingPricePerStrip': double.tryParse(_sellingPriceController.text) ?? 0.0,

      // Inventory Breakdown (Editable in this form)
      'boxesAvailable': boxes,
      'stripsPerBox': stripsInBox,
      'unitsPerStrip': tabletsInStrip, // units/tablets per strip
      'totalStockInUnits': totalStockInUnits, // CRITICAL: Recalculated stock

      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      // Update the document in Firestore
      await _firestore
          .collection('artifacts')
          .doc(_appId)
          .collection('users')
          .doc(_userId)
          .collection('inventory')
          .doc(_selectedMedicineDoc!.id) // Use the document ID to target the update
          .update(medicineUpdateData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Medicine ${_nameController.text} updated successfully! New Stock: $totalStockInUnits', style: TextStyle(color: whiteBg)),
            backgroundColor: primaryTeal,
          ),
        );
      }
      // Reset to search mode after update
      setState(() {
        _selectedMedicineDoc = null;
        _searchController.clear();
        _searchQuery = '';
      });

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating medicine: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // --- Helper Widget for Modern Floating Label Text Fields ---
  Widget _buildTextField(
      String label,
      TextEditingController controller,
      IconData icon, {
        TextInputType keyboardType = TextInputType.text,
        bool isReadOnly = false,
        String? Function(String?)? validator,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        readOnly: isReadOnly,
        validator: validator ?? (value) {
          if (value == null || value.isEmpty) return 'Required';
          if (keyboardType == TextInputType.number) {
            if (double.tryParse(value) == null) return 'Invalid number';
          }
          return null;
        },
        style: const TextStyle(fontSize: 16, color: Colors.black87),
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
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: whiteBg,
      appBar: AppBar(
        title: Text(
          _selectedMedicineDoc == null ? 'Find Medicine to Update' : 'Update Medicine',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: primaryTeal,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 4,
        actions: [
          if (_selectedMedicineDoc != null)
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Cancel Update',
              onPressed: () {
                setState(() {
                  _selectedMedicineDoc = null;
                });
              },
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(25.0),
        child: _selectedMedicineDoc == null
            ? _buildSearchStage() // Show Search View
            : _buildUpdateForm(), // Show Update Form
      ),
    );
  }

  // --- Stage 1: Search View (Uses StreamBuilder) ---
  Widget _buildSearchStage() {
    if (_userId.isEmpty || _userId == 'unknown_user') {
      return const Center(child: Text('User not authenticated. Please log in.'));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Search & Select Medicine",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: primaryTeal,
          ),
        ),
        const SizedBox(height: 15),

        // Search Bar
        TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() {
              _searchQuery = value.toLowerCase();
            });
          },
          decoration: InputDecoration(
            labelText: 'Search by ID, Name, or Batch No.',
            labelStyle: TextStyle(color: primaryTeal),
            prefixIcon: Icon(Icons.search, color: primaryTeal.withOpacity(0.7)),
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
        const SizedBox(height: 20),

        // Search Results List (StreamBuilder)
        Expanded(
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
                return Center(child: Text('No medicines available in inventory.', style: TextStyle(fontSize: 16, color: Colors.grey.shade400)));
              }

              // Filter documents based on search query
              final filteredDocs = snapshot.data!.docs.where((doc) {
                if (_searchQuery.isEmpty) return false; // Don't show results until user types
                final data = doc.data();
                final id = (data['medicineId'] ?? '').toString().toLowerCase();
                final name = (data['name'] ?? '').toString().toLowerCase();
                final batch = (data['batchNo'] ?? '').toString().toLowerCase();
                return id.contains(_searchQuery) || name.contains(_searchQuery) || batch.contains(_searchQuery);
              }).toList();

              if (_searchQuery.isEmpty) {
                return Center(child: Text('Start typing to search inventory.', style: TextStyle(fontSize: 16, color: Colors.grey.shade400)));
              }

              if (filteredDocs.isEmpty) {
                return Center(child: Text('No results found for "$_searchQuery".', style: TextStyle(fontSize: 16, color: Colors.grey.shade600)));
              }

              return ListView.builder(
                itemCount: filteredDocs.length,
                itemBuilder: (context, index) {
                  final doc = filteredDocs[index];
                  final medicine = doc.data();
                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    child: ListTile(
                      leading: Icon(Icons.medication_liquid_outlined, color: primaryTeal),
                      title: Text(medicine['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${medicine['company'] ?? 'N/A'} | Batch: ${medicine['batchNo'] ?? 'N/A'} | Stock: ${medicine['totalStockInUnits'] ?? 0} units'),
                      trailing: Icon(Icons.arrow_forward_ios, size: 16, color: primaryTeal),
                      onTap: () => _selectMedicine(doc),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // --- Stage 2: Update Form ---
  Widget _buildUpdateForm() {
    final medicineData = _selectedMedicineDoc!.data();

    return SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Medicine Header
            Text(
              "Editing: ${_nameController.text}",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: primaryTeal,
              ),
            ),
            Text(
              "Company: ${_companyController.text} | Batch No: ${_batchNoController.text}",
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const Divider(height: 30),

            // --- NON-EDITABLE INFO ---
            _buildSectionHeader("Identification (Read-only)"),
            _buildTextField("Medicine ID", _idController, Icons.qr_code_2, isReadOnly: true),
            _buildTextField("Dosage Form", TextEditingController(text: medicineData['dosageForm'] ?? 'N/A'), Icons.palette_outlined, isReadOnly: true),

            const SizedBox(height: 10),

            // --- EDITABLE PRICING ---
            _buildSectionHeader("Pricing Update (₹)"),
            _buildTextField("Purchase Rate (Box)", _rateController, Icons.attach_money, keyboardType: TextInputType.number),
            _buildTextField("MRP Per Unit", _mrpController, Icons.local_offer_outlined, keyboardType: TextInputType.number),
            _buildTextField("Selling Price (Strip)", _sellingPriceController, Icons.shopping_cart_outlined, keyboardType: TextInputType.number),

            const SizedBox(height: 10),

            // --- EDITABLE INVENTORY ---
            _buildSectionHeader("Inventory Update"),
            Text(
              "Modify stock by updating the number of Boxes. Strips/Units data is fixed per batch.",
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 10),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildTextField("Boxes Available", _boxesController, Icons.inventory_2_outlined, keyboardType: TextInputType.number),
                ),
                const SizedBox(width: 10),
                // Display fixed values for context
                Expanded(
                  child: _buildTextField("Strips/Box", _stripsInBoxController, Icons.view_week_outlined, isReadOnly: true),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTextField("Units/Strip", _tabletsInStripController, Icons.circle_outlined, isReadOnly: true),
                ),
              ],
            ),

            Text(
              "Current Total Stock: ${(medicineData['totalStockInUnits'] ?? 0)} units",
              style: TextStyle(color: primaryTeal, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 30),

            // --- Update Button ---
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _updateMedicine,
                icon: _isLoading
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                    : const Icon(Icons.save_outlined, color: Colors.white),
                label: Text(
                  _isLoading ? "SAVING..." : "SAVE CHANGES",
                  style: const TextStyle(
                    fontSize: 18,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryTeal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 8,
                  shadowColor: primaryTeal.withOpacity(0.5),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // --- Section Header Helper ---
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15, top: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: primaryTeal.withOpacity(0.85),
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}