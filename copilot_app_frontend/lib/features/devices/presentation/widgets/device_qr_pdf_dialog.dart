import 'dart:html' as html;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:ui' as ui;

import '../../../../core/services/secure_barcode_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/device.dart';

class DeviceQrPdfDialog extends StatefulWidget {
  final List<Device> devices;

  const DeviceQrPdfDialog({super.key, required this.devices});

  static Future<void> show(BuildContext context, {required List<Device> devices}) {
    return showDialog(
      context: context,
      builder: (context) => DeviceQrPdfDialog(devices: devices),
    );
  }

  @override
  State<DeviceQrPdfDialog> createState() => _DeviceQrPdfDialogState();
}

class _DeviceQrPdfDialogState extends State<DeviceQrPdfDialog> {
  bool _isGenerating = false;
  String? _error;

  Future<void> _generateAndDownloadPdf() async {
    setState(() {
      _isGenerating = true;
      _error = null;
    });

    try {
      // Initialize secure barcode service
      await SecureBarcode.initialize();
      
      final pdf = pw.Document();

      // Generate secure QR codes for each device (same as "Show QR Code" button)
      final qrImages = <Uint8List>[];
      for (final device in widget.devices) {
        // Create secure token (same as SecureQrCode widget)
        final token = SecureBarcode.createToken(
          type: 'device',
          identifier: device.deviceId,
          expiryMinutes: 60 * 24 * 365, // 1 year expiry for printed QR codes
        );
        final qrImage = await _generateQrImage(token);
        qrImages.add(qrImage);
      }

      // Create PDF pages with QR codes (4 per page in a 2x2 grid)
      final devicesPerPage = 4;
      for (var pageIndex = 0; pageIndex < (widget.devices.length / devicesPerPage).ceil(); pageIndex++) {
        final startIndex = pageIndex * devicesPerPage;
        final endIndex = (startIndex + devicesPerPage).clamp(0, widget.devices.length);
        final pageDevices = widget.devices.sublist(startIndex, endIndex);
        final pageQrImages = qrImages.sublist(startIndex, endIndex);

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(20),
            build: (context) {
              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Device QR Codes',
                    style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    'Page ${pageIndex + 1} of ${(widget.devices.length / devicesPerPage).ceil()}',
                    style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Expanded(
                    child: pw.GridView(
                      crossAxisCount: 2,
                      mainAxisSpacing: 20,
                      crossAxisSpacing: 20,
                      children: List.generate(pageDevices.length, (index) {
                        final device = pageDevices[index];
                        final qrImage = pageQrImages[index];
                        return _buildQrCard(device, qrImage);
                      }),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      }

      // Generate PDF bytes
      final pdfBytes = await pdf.save();

      // Download the PDF
      final blob = html.Blob([pdfBytes], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', 'device_qr_codes_${DateTime.now().millisecondsSinceEpoch}.pdf')
        ..click();
      html.Url.revokeObjectUrl(url);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF downloaded with ${widget.devices.length} QR codes'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isGenerating = false;
      });
    }
  }

  Future<Uint8List> _generateQrImage(String data) async {
    final qrPainter = QrPainter(
      data: data,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      color: const Color(0xFF000000),
      emptyColor: const Color(0xFFFFFFFF),
    );

    final image = await qrPainter.toImage(200);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  /// Generate AP name (hotspot name) from device ID
  /// Format: copilotai-xxxx (last 4 chars of device ID)
  String _getApName(String deviceId) {
    final shortId = deviceId.length >= 4 
        ? deviceId.substring(deviceId.length - 4).toLowerCase() 
        : deviceId.toLowerCase();
    return 'copilotai-$shortId';
  }

  pw.Widget _buildQrCard(Device device, Uint8List qrImage) {
    final apName = _getApName(device.deviceId);
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Image(pw.MemoryImage(qrImage), width: 150, height: 150),
          pw.SizedBox(height: 12),
          pw.Text(
            device.deviceId,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              font: pw.Font.courier(),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Type: ${device.deviceType}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  'WiFi: ',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
                pw.Text(
                  apName,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(LucideIcons.printer, color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Print Device QR Codes',
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${widget.devices.length} device(s) selected',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                  color: AppColors.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Device list preview
            Container(
              constraints: const BoxConstraints(maxHeight: 300),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(12),
                itemCount: widget.devices.length,
                separatorBuilder: (_, __) => const Divider(height: 16),
                itemBuilder: (context, index) {
                  final device = widget.devices[index];
                  final apName = _getApName(device.deviceId);
                  return Row(
                    children: [
                      Icon(LucideIcons.cpu, size: 16, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              device.deviceId,
                              style: GoogleFonts.robotoMono(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(LucideIcons.wifi, size: 12, color: AppColors.textSecondary),
                                const SizedBox(width: 4),
                                Text(
                                  apName,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          device.deviceType,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.alertCircle, size: 16, color: AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: GoogleFonts.inter(fontSize: 12, color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _isGenerating ? null : () => Navigator.of(context).pop(),
                  child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _isGenerating ? null : _generateAndDownloadPdf,
                  icon: _isGenerating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(LucideIcons.download, size: 18),
                  label: Text(
                    _isGenerating ? 'Generating...' : 'Download PDF',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
