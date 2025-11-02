import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddMedicineScreen extends StatefulWidget {
  const AddMedicineScreen({super.key});

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  // 🎨 Color Palette (Consistent with Teal Theme)
  final Color primaryTeal = const Color(0xFF00A389); // Main action color
  final Color accentLightMint = const Color(0xFFE0F7FA); // Light background accent
  final Color whiteBg = Colors.white;

  // 🚀 Firebase Instances 🚀
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _appId = const String.fromEnvironment('app_id', defaultValue: 'default-app-id');
  String _userId = '';

  // --- Controllers and State ---
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final TextEditingController _idController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _saltController = TextEditingController();
  final TextEditingController _strengthController = TextEditingController();
  String? _dosageFormValue;
  final TextEditingController _batchNoController = TextEditingController();

  final TextEditingController _mfgDateController = TextEditingController();
  final TextEditingController _expiryDateController = TextEditingController();

  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _mrpController = TextEditingController();
  final TextEditingController _sellingPriceController = TextEditingController();

  final TextEditingController _boxesController = TextEditingController();
  final TextEditingController _stripsInBoxController = TextEditingController();
  final TextEditingController _tabletsInStripController = TextEditingController();

  // Date holders to store DateTime objects for Firestore
  DateTime? _mfgDate;
  DateTime? _expiryDate;

  // Dosage Form options
  final List<String> _dosageForms = [
    'Tablet',
    'Capsule',
    'Syrup',
    'Injection',
    'Cream',
    'Ointment',
    'Drops',
  ];

  @override
  void initState() {
    super.initState();
    _userId = _auth.currentUser?.uid ?? 'unknown_user';
  }

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    _companyController.dispose();
    _saltController.dispose();
    _strengthController.dispose();
    _batchNoController.dispose();
    _mfgDateController.dispose();
    _expiryDateController.dispose();
    _rateController.dispose();
    _mrpController.dispose();
    _sellingPriceController.dispose();
    _boxesController.dispose();
    _stripsInBoxController.dispose();
    _tabletsInStripController.dispose();
    super.dispose();
  }

  // --- Date Picker Logic ---
  Future<void> _selectDate(BuildContext context, TextEditingController controller, bool isExpiry) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: primaryTeal,
            colorScheme: ColorScheme.light(primary: primaryTeal),
            buttonTheme: const ButtonThemeData(textTheme: ButtonTextTheme.primary),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      if (isExpiry) {
        _expiryDate = picked;
      } else {
        _mfgDate = picked;
      }
      controller.text = DateFormat('dd-MM-yyyy').format(picked);
    }
  }

  // --- Submission Logic ---
  void _addMedicine() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields correctly.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    if (_userId == 'unknown_user' || _userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User not authenticated. Cannot save data.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _isLoading = true);

    // --- 1. Calculate Total Stock in Tablets ---
    final int boxes = int.tryParse(_boxesController.text) ?? 0;
    final int stripsInBox = int.tryParse(_stripsInBoxController.text) ?? 0;
    final int tabletsInStrip = int.tryParse(_tabletsInStripController.text) ?? 0;

    // Total Stock (in tablets/units)
    final int totalStockInUnits = boxes * stripsInBox * tabletsInStrip;

    // --- 2. Prepare Data Map ---
    final medicineData = {
      'medicineId': _idController.text.trim(),
      'name': _nameController.text.trim(),
      'company': _companyController.text.trim(),
      'salt': _saltController.text.trim(),
      'strength': _strengthController.text.trim(),
      'dosageForm': _dosageFormValue,
      'batchNo': _batchNoController.text.trim(),

      'mfgDate': _mfgDate != null ? Timestamp.fromDate(_mfgDate!) : null,
      'expiryDate': _expiryDate != null ? Timestamp.fromDate(_expiryDate!) : null,

      'purchaseRatePerBox': double.tryParse(_rateController.text) ?? 0.0,
      'mrpPerUnit': double.tryParse(_mrpController.text) ?? 0.0,
      'sellingPricePerStrip': double.tryParse(_sellingPriceController.text) ?? 0.0,

      // Inventory Breakdown
      'boxesAvailable': boxes,
      'stripsPerBox': stripsInBox,
      'unitsPerStrip': tabletsInStrip, // units/tablets per strip
      'totalStockInUnits': totalStockInUnits, // CRITICAL: Total stock for quick reference

      'createdBy': _userId,
      'createdAt': FieldValue.serverTimestamp(),
    };

    // --- 3. Determine Firestore Path and Save ---
    // Path: /artifacts/{appId}/users/{userId}/inventory/{documentId}
    final inventoryCollectionPath = _firestore
        .collection('artifacts')
        .doc(_appId)
        .collection('users')
        .doc(_userId)
        .collection('inventory');

    try {
      await inventoryCollectionPath.add(medicineData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_nameController.text} added to inventory. Total Units: $totalStockInUnits', style: TextStyle(color: whiteBg)),
            backgroundColor: primaryTeal,
          ),
        );
        _resetForm(); // Clear fields after successful submission
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding medicine: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // --- Helper Method to Clear Form ---
  void _resetForm() {
    _formKey.currentState!.reset();
    _idController.clear();
    _nameController.clear();
    _companyController.clear();
    _saltController.clear();
    _strengthController.clear();
    _batchNoController.clear();
    _mfgDateController.clear();
    _expiryDateController.clear();
    _rateController.clear();
    _mrpController.clear();
    _sellingPriceController.clear();
    _boxesController.clear();
    _stripsInBoxController.clear();
    _tabletsInStripController.clear();
    setState(() {
      _dosageFormValue = null;
      _mfgDate = null;
      _expiryDate = null;
    });
  }


  // --- Helper Widget for Modern Floating Label Text Fields ---
  Widget _buildTextField(
      String label,
      TextEditingController controller,
      IconData icon, {
        TextInputType keyboardType = TextInputType.text,
        String? Function(String?)? validator,
        bool isReadOnly = false,
        VoidCallback? onTap,
        bool isRequired = true,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        readOnly: isReadOnly,
        onTap: onTap,
        style: const TextStyle(fontSize: 16, color: Colors.black87),
        validator: validator ??
                (value) {
              if (isRequired && (value == null || value.isEmpty)) {
                return 'Please enter the $label';
              }
              return null;
            },
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
          prefixIcon: Icon(icon, color: primaryTeal.withOpacity(0.7)),
          suffixIcon: onTap != null ? Icon(Icons.calendar_today, color: primaryTeal.withOpacity(0.7)) : null,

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
            color: primaryTeal,
            letterSpacing: 0.5,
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
        title: const Text('Add New Medicine', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: primaryTeal,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. --- BASIC INFORMATION ---
              _buildSectionHeader("Basic Details"),
              _buildTextField("Medicine ID", _idController, Icons.qr_code_2, isRequired: false), // Optional
              _buildTextField("Medicine Name", _nameController, Icons.medical_services_outlined),
              _buildTextField("Company Name", _companyController, Icons.business_outlined),
              _buildTextField("Salt/Chemical Name", _saltController, Icons.science_outlined, isRequired: false),

              // 2. --- DOSAGE AND BATCH ---
              _buildSectionHeader("Classification & Batch"),
              _buildTextField("Strength (mg/ml)", _strengthController, Icons.tune, keyboardType: TextInputType.number, isRequired: false),

              // Dosage Form Dropdown
              _buildDosageFormDropdown(),

              _buildTextField("Batch No.", _batchNoController, Icons.vpn_key_outlined),

              // Date Pickers
              Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      "MFG Date",
                      _mfgDateController,
                      Icons.date_range,
                      isReadOnly: true,
                      onTap: () => _selectDate(context, _mfgDateController, false), // False = not expiry
                      isRequired: false,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: _buildTextField(
                      "Expiry Date",
                      _expiryDateController,
                      Icons.date_range,
                      isReadOnly: true,
                      onTap: () => _selectDate(context, _expiryDateController, true), // True = expiry
                      validator: (v) => _expiryDate == null ? 'Expiry date is required' : null,
                    ),
                  ),
                ],
              ),

              // 3. --- PRICING ---
              _buildSectionHeader("Pricing (₹)"),
              _buildTextField(
                "Purchase Rate (Box)",
                _rateController,
                Icons.attach_money,
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.isEmpty) return 'Required';
                  if (double.tryParse(val) == null) return 'Invalid number';
                  return null;
                },
              ),
              _buildTextField(
                "MRP Per Unit",
                _mrpController,
                Icons.local_offer_outlined,
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.isEmpty) return 'Required';
                  if (double.tryParse(val) == null) return 'Invalid number';
                  return null;
                },
              ),
              _buildTextField(
                "Selling Price (Strip)",
                _sellingPriceController,
                Icons.shopping_cart_outlined,
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.isEmpty) return 'Required';
                  if (double.tryParse(val) == null) return 'Invalid number';
                  return null;
                },
              ),

              // 4. --- TOTAL QUANTITY ---
              _buildSectionHeader("Inventory Quantity"),
              Text(
                "Define the number of Boxes, Strips per Box, and Units per Strip. Total stock is calculated automatically.",
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const SizedBox(height: 10),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildQuantityField("Boxes", _boxesController, Icons.inventory_2_outlined),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildQuantityField("Strips/Box", _stripsInBoxController, Icons.view_week_outlined),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildQuantityField("Units/Strip", _tabletsInStripController, Icons.circle_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 40),

              // --- ADD MEDICINE BUTTON ---
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _addMedicine,
                  icon: _isLoading
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                      : const Icon(Icons.add_box_outlined, color: Colors.white),
                  label: Text(
                    _isLoading ? "SAVING..." : "ADD MEDICINE TO INVENTORY",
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
      ),
    );
  }

  // Helper for Quantity fields (smaller and numeric)
  Widget _buildQuantityField(
      String label,
      TextEditingController controller,
      IconData icon,
      ) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      style: const TextStyle(fontSize: 16, color: Colors.black87),
      validator: (value) {
        if (value == null || value.isEmpty) return 'Req';
        if (int.tryParse(value) == null) return 'Num';
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: 12, color: primaryTeal),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: '0',
        hintStyle: TextStyle(color: Colors.grey.shade400),
        prefixIcon: Icon(icon, color: primaryTeal.withOpacity(0.6), size: 18),
        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        filled: true,
        fillColor: accentLightMint.withOpacity(0.5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primaryTeal, width: 2.0),
        ),
      ),
    );
  }

  // Helper for Dosage Form Dropdown
  Widget _buildDosageFormDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: DropdownButtonFormField<String>(
        value: _dosageFormValue,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
          prefixIcon: Icon(Icons.palette_outlined, color: primaryTeal.withOpacity(0.7)),
          labelText: "Dosage Form",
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
        ),
        hint: Text('Select Dosage Form', style: TextStyle(color: Colors.grey.shade600)),
        items: _dosageForms
            .map((form) => DropdownMenuItem(
          value: form,
          child: Text(form),
        ))
            .toList(),
        onChanged: (String? newValue) {
          setState(() {
            _dosageFormValue = newValue;
          });
        },
        validator: (value) {
          if (value == null) {
            return 'Please select the dosage form.';
          }
          return null;
        },
      ),
    );
  }
}
