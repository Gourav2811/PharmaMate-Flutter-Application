// 📄 pdf_utils.dart (UPDATED to match the visual receipt and use dynamic address/phone)
import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';

Future<File> generateInvoicePdf(Map<String, dynamic> transactionData) async {
  final pdf = pw.Document();
  final String pharmacyName = transactionData['pharmacyName'] ?? 'Pharmacy POS';
  final String pharmacyAddress = transactionData['pharmacyAddress'] ?? 'Address N/A'; // 🌟 New
  final String pharmacyPhone = transactionData['pharmacyPhone'] ?? 'Phone N/A'; // 🌟 New
  final String transactionId = transactionData['transactionId'] ?? 'N/A';
  final String saleDateTime = transactionData['saleDateTime'] ?? 'N/A';
  final String pharmacistName = transactionData['pharmacistName'] ?? 'N/A';
  final double discountPercent = transactionData['discountPercent'] ?? 0.0;

  final font = await PdfGoogleFonts.poppinsRegular();
  final boldFont = await PdfGoogleFonts.poppinsBold();

  // Helper to build detail rows for the top section (Bill No, Date, Pharmacist)
  pw.Widget _buildReceiptDetailRow(pw.Font f, String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.0),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(font: f, fontSize: 10)),
          pw.Text(value, style: pw.TextStyle(font: f, fontWeight: pw.FontWeight.bold, fontSize: 10)),
        ],
      ),
    );
  }

  // Helper to build the final summary rows
  pw.Widget _buildReceiptSummaryRow(pw.Font f, String label, double value, {bool isTotal = false, bool isDiscount = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4.0),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
              label,
              style: pw.TextStyle(
                  font: isTotal ? boldFont : f,
                  fontSize: isTotal ? 16 : 14,
                  fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal
              )
          ),
          pw.Text(
            '₹${value.abs().toStringAsFixed(2)}',
            style: pw.TextStyle(
              font: isTotal ? boldFont : f,
              fontSize: isTotal ? 16 : 14,
              fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: isDiscount ? PdfColors.red : PdfColors.black,
            ),
          ),
        ],
      ),
    );
  }


  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a6,
      build: (pw.Context context) {
        return pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColor.fromInt(0xFF00A389), width: 2),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          padding: const pw.EdgeInsets.all(15),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              // Header (Now uses dynamic address/phone)
              pw.Text(
                pharmacyName,
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, font: boldFont, color: PdfColor.fromInt(0xFF00A389)),
              ),
              pw.Text(
                pharmacyAddress, // 🌟 Dynamic
                style: pw.TextStyle(fontSize: 9, font: font),
              ),
              pw.Text(
                'Ph: $pharmacyPhone', // 🌟 Dynamic
                style: pw.TextStyle(fontSize: 9, font: font),
              ),
              pw.Divider(height: 15, thickness: 1, color: PdfColors.grey700),

              // Transaction Info
              _buildReceiptDetailRow(font, 'Bill No:', transactionId),
              _buildReceiptDetailRow(font, 'Date:', saleDateTime),
              _buildReceiptDetailRow(font, 'Pharmacist:', pharmacistName),
              pw.Divider(height: 15, thickness: 1, color: PdfColors.grey700),

              // ... (rest of the Item table and Summary logic)

              // Item Table Header
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4.0),
                child: pw.Row(
                  children: [
                    pw.Expanded(flex: 3, child: pw.Text('ITEM', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: boldFont, fontSize: 10))),
                    pw.Expanded(flex: 1, child: pw.Text('QTY', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: boldFont, fontSize: 10))),
                    pw.Expanded(flex: 1, child: pw.Text('PRICE', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: boldFont, fontSize: 10))),
                    pw.Expanded(flex: 1, child: pw.Text('TOTAL', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: boldFont, fontSize: 10))),
                  ],
                ),
              ),
              pw.Divider(height: 10, color: PdfColors.grey700),

              // Item List
              ...((transactionData['cartItems'] as List).map((item) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2.0),
                  child: pw.Row(
                    children: [
                      pw.Expanded(flex: 3, child: pw.Text(item['name'], style: pw.TextStyle(font: font, fontSize: 10))),
                      pw.Expanded(flex: 1, child: pw.Text(item['quantitySold'].toString(), textAlign: pw.TextAlign.right, style: pw.TextStyle(font: font, fontSize: 10))),
                      pw.Expanded(flex: 1, child: pw.Text((item['unitPrice'] as double).toStringAsFixed(2), textAlign: pw.TextAlign.right, style: pw.TextStyle(font: font, fontSize: 10))),
                      pw.Expanded(flex: 1, child: pw.Text((item['totalPrice'] as double).toStringAsFixed(2), textAlign: pw.TextAlign.right, style: pw.TextStyle(font: font, fontSize: 10, fontWeight: pw.FontWeight.bold))),
                    ],
                  ),
                );
              }).toList()),

              pw.Divider(height: 10, color: PdfColors.grey700),

              // Totals Summary
              pw.Align(
                alignment: pw.Alignment.topRight,
                child: pw.SizedBox(
                  width: double.infinity,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      _buildReceiptSummaryRow(font, 'Subtotal:', transactionData['subtotal']),
                      _buildReceiptSummaryRow(font, 'Discount (${discountPercent.toStringAsFixed(0)}%):', -(transactionData['discountAmount'] ?? 0.0), isDiscount: true),
                      pw.Divider(color: PdfColors.black, thickness: 1.5, height: 10),
                      _buildReceiptSummaryRow(boldFont, 'GRAND TOTAL:', transactionData['grandTotal'], isTotal: true),
                    ],
                  ),
                ),
              ),

              pw.SizedBox(height: 20),
              pw.Center(
                child: pw.Text('Thank You for your purchase!', style: pw.TextStyle(font: font, fontStyle: pw.FontStyle.italic, fontSize: 10)),
              ),
            ],
          ),
        );
      },
    ),
  );

  // Save the PDF locally
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/invoice_$transactionId.pdf');
  await file.writeAsBytes(await pdf.save());

  return file;
}