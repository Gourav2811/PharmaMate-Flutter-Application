import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DeleteMedicineScreen extends StatefulWidget {
  const DeleteMedicineScreen({super.key});

  @override
  State<DeleteMedicineScreen> createState() => _DeleteMedicineScreenState();
}

class _DeleteMedicineScreenState extends State<DeleteMedicineScreen> {
  // 🎨 Color Palette
  final Color primaryTeal = const Color(0xFF00A389);
  final Color accentLightMint = const Color(0xFFE0F7FA);
  final Color whiteBg = Colors.white;
  final Color deleteRed = const Color(0xFFE53935);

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
  bool _isDeleting = false;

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

  // --- Select Medicine for Deletion ---
  void _selectMedicine(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    setState(() {
      _selectedMedicineDoc = doc;
      _searchController.clear();
      _searchQuery = '';
    });
  }

  // --- Deletion Logic ---
  void _deleteMedicine() async {
    if (_selectedMedicineDoc == null) return;

    // Safety check for authentication
    if (_userId == 'unknown_user' || _userId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not authenticated. Cannot delete data.'), backgroundColor: Colors.redAccent),
        );
      }
      return;
    }

    final medicineData = _selectedMedicineDoc!.data();
    final deletedName = medicineData['name'] ?? 'N/A Medicine';
    final docId = _selectedMedicineDoc!.id;

    setState(() => _isDeleting = true);

    try {
      // ⚡ Perform the Firestore delete operation
      await _firestore
          .collection('artifacts')
          .doc(_appId)
          .collection('users')
          .doc(_userId)
          .collection('inventory')
          .doc(docId)
          .delete();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Medicine "$deletedName" has been successfully removed.', style: TextStyle(color: whiteBg)),
            backgroundColor: deleteRed,
            duration: const Duration(seconds: 3),
          ),
        );
      }

      // Reset to search mode after deletion
      setState(() {
        _selectedMedicineDoc = null;
      });

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting medicine: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  // --- Confirmation Dialog ---
  void _showConfirmationDialog() {
    if (_selectedMedicineDoc == null) return;
    final medicineData = _selectedMedicineDoc!.data();
    final name = medicineData['name'] ?? 'N/A';
    final batch = medicineData['batchNo'] ?? 'N/A';

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: deleteRed),
              const SizedBox(width: 10),
              const Text('Confirm Deletion'),
            ],
          ),
          content: Text(
            'Are you sure you want to permanently delete "$name" (Batch: $batch)?\n\nThis action cannot be undone.',
            style: const TextStyle(height: 1.4),
          ),
          actions: <Widget>[
            TextButton(
              child: Text('Cancel', style: TextStyle(color: primaryTeal)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: deleteRed,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: _isDeleting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text(
                'Delete',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              onPressed: _isDeleting ? null : () {
                Navigator.of(context).pop(); // Close dialog
                _deleteMedicine(); // Proceed with deletion
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_userId.isEmpty || _userId == 'unknown_user') {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Delete Medicine', style: TextStyle(color: Colors.white)),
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
        title: Text(
          _selectedMedicineDoc == null ? 'Find Medicine to Delete' : 'Confirm Deletion',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: primaryTeal,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 4,
        actions: [
          if (_selectedMedicineDoc != null)
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Return to Search',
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
            : _buildConfirmationView(), // Show Confirmation View
      ),
    );
  }

  // --- Stage 1: Search View (Uses StreamBuilder) ---
  Widget _buildSearchStage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Search Inventory for Deletion",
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
                if (_searchQuery.isEmpty) return false;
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
                      leading: Icon(Icons.delete_sweep_outlined, color: deleteRed),
                      title: Text(medicine['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${medicine['company'] ?? 'N/A'} | Batch: ${medicine['batchNo'] ?? 'N/A'} | Stock: ${medicine['totalStockInUnits'] ?? 0} units'),
                      trailing: Icon(Icons.chevron_right, size: 24, color: deleteRed),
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

  // --- Stage 2: Confirmation View ---
  Widget _buildConfirmationView() {
    final medData = _selectedMedicineDoc!.data();

    // Helper function to build detail rows
    Widget detailRow(String label, String value, {Color? color}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Text(
                '$label:',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: color ?? Colors.black87,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.dangerous_outlined, color: deleteRed, size: 30),
            const SizedBox(width: 10),
            Text(
              "Delete Confirmation",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: deleteRed,
              ),
            ),
          ],
        ),
        const Divider(height: 30),

        // Medicine Details for Confirmation
        detailRow("Name", medData['name'] ?? 'N/A'),
        detailRow("ID", medData['medicineId'] ?? 'N/A'),
        detailRow("Company", medData['company'] ?? 'N/A'),
        detailRow("Batch No.", medData['batchNo'] ?? 'N/A', color: primaryTeal),
        detailRow("Total Units", (medData['totalStockInUnits'] ?? 0).toString(), color: deleteRed),

        const SizedBox(height: 40),

        Text(
          "WARNING: Pressing the button below will permanently remove all records of this medicine from the inventory. This action is irreversible.",
          style: TextStyle(
            fontSize: 14,
            color: deleteRed.withOpacity(0.8),
            fontStyle: FontStyle.italic,
          ),
        ),

        const SizedBox(height: 20),

        // --- Delete Button ---
        SizedBox(
          width: double.infinity,
          height: 55,
          child: ElevatedButton.icon(
            onPressed: _isDeleting ? null : _showConfirmationDialog,
            icon: _isDeleting
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                : const Icon(Icons.delete_forever, color: Colors.white),
            label: Text(
              _isDeleting ? "DELETING..." : "PROCEED TO DELETE",
              style: const TextStyle(
                fontSize: 18,
                color: Colors.white,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: deleteRed,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 8,
            ),
          ),
        ),
      ],
    );
  }
}