import 'dart:typed_data';
import 'dart:html' as html;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/trip_report.dart';

class TripReportPdfGenerator {
  static Future<Uint8List> generatePdf(TripReport report, String date) async {
    final pdf = pw.Document();

    // Load logo image
    Uint8List? logoBytes;
    try {
      final logoData = await rootBundle.load('assets/images/logo-black.png');
      logoBytes = logoData.buffer.asUint8List();
    } catch (e) {
      debugPrint('Could not load logo: $e');
    }

    // Load vehicle image from network
    Uint8List? vehicleImageBytes;
    final vehicleImageUrl = report.vehicleDetails.vehicleImage;
    if (vehicleImageUrl != null && vehicleImageUrl.isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(vehicleImageUrl));
        if (response.statusCode == 200) {
          vehicleImageBytes = response.bodyBytes;
        }
      } catch (e) {
        debugPrint('Could not load vehicle image: $e');
      }
    }

    // Load trip images from network
    final List<Uint8List> tripImageBytes = [];
    for (final tripImage in report.tripImages.take(4)) {
      try {
        final imageUrl = tripImage.thumbnailUrl.isNotEmpty ? tripImage.thumbnailUrl : tripImage.imageUrl;
        if (imageUrl.isNotEmpty) {
          final response = await http.get(Uri.parse(imageUrl));
          if (response.statusCode == 200) {
            tripImageBytes.add(response.bodyBytes);
          }
        }
      } catch (e) {
        debugPrint('Could not load trip image: $e');
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return [
            // Header with logo and date
            _buildHeader(logoBytes, date),
            pw.SizedBox(height: 24),
            
            // Vehicle Details Section
            _buildVehicleDetailsSection(report.vehicleDetails, vehicleImageBytes),
            pw.SizedBox(height: 24),
            
            // Speed Gauges Section
            _buildSpeedGaugesSection(report.speedAnalysis),
            pw.SizedBox(height: 24),
            
            // APS Events Section
            _buildApsEventsSection(report.apsEvents),
            pw.SizedBox(height: 24),
            
            // Trip Images Section
            _buildTripImagesSection(report.tripImages, tripImageBytes),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildHeader(Uint8List? logoBytes, String date) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (logoBytes != null)
              pw.Image(pw.MemoryImage(logoBytes), width: 120, height: 40)
            else
              pw.Text(
                'CoPilot AI',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            pw.SizedBox(height: 4),
            // pw.Text(
            //   'Your driving assistant™',
            //   style: const pw.TextStyle(
            //     fontSize: 10,
            //     color: PdfColors.grey600,
            //   ),
            // ),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            // pw.Text(
            //   'Vehicle Trip Report',
            //   style: pw.TextStyle(
            //     fontSize: 20,
            //     fontWeight: pw.FontWeight.bold,
            //   ),
            // ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                date,
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildVehicleDetailsSection(VehicleDetails details, Uint8List? vehicleImageBytes) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(20),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColors.grey200),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Vehicle Details',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1B4332'),
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Vehicle Image
              pw.Container(
                width: 140,
                height: 90,
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: vehicleImageBytes != null
                    ? pw.ClipRRect(
                        horizontalRadius: 8,
                        verticalRadius: 8,
                        child: pw.Image(
                          pw.MemoryImage(vehicleImageBytes),
                          fit: pw.BoxFit.cover,
                          width: 140,
                          height: 90,
                        ),
                      )
                    : pw.Center(
                        child: pw.Text(
                          'Vehicle Image',
                          style: const pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.grey500,
                          ),
                        ),
                      ),
              ),
              pw.SizedBox(width: 24),
              // Vehicle Info
              pw.Expanded(
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildInfoItem('Vehicle ID', details.vehicleId.toString()),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Departure', details.departure),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Starting time', details.startTime),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildInfoItem('Vehicle Number', details.vehicleNumber),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Arrival', details.arrival),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Arriving Time', details.endTime),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildInfoItem(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey600,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildSpeedGaugesSection(SpeedAnalysis speedAnalysis) {
    return pw.Row(
      children: [
        pw.Expanded(
          child: _buildSpeedGaugeCard(
            title: 'Top Speed',
            speed: speedAnalysis.topSpeed,
            change: speedAnalysis.topSpeedChange,
            flipArc: true,
          ),
        ),
        pw.SizedBox(width: 16),
        pw.Expanded(
          child: _buildSpeedGaugeCard(
            title: 'Lowest Speed',
            speed: speedAnalysis.lowestSpeed,
            change: speedAnalysis.lowestSpeedChange,
            flipArc: true,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildSpeedGaugeCard({
    required String title,
    required double speed,
    required double change,
    bool flipArc = false,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(20),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColors.grey200),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 20),
          // Semi-circle gauge using CustomPaint
          pw.SizedBox(
            width: 180,
            height: 100,
            child: pw.CustomPaint(
              size: const PdfPoint(180, 100),
              painter: (canvas, size) {
                _drawSemiCircleGauge(canvas, size, speed, 120, flipArc: flipArc);
              },
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '${speed.toInt()}km/h',
            style: pw.TextStyle(
              fontSize: 32,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.black,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)}% than last trip',
            style: pw.TextStyle(
              fontSize: 10,
              color: change >= 0 ? PdfColors.green600 : PdfColors.red,
            ),
          ),
        ],
      ),
    );
  }

  static void _drawSemiCircleGauge(PdfGraphics canvas, PdfPoint size, double speed, double maxSpeed, {bool flipArc = false}) {
    final centerX = size.x / 2;
    final centerY = flipArc ? 5.0 : size.y - 5.0; // Center at top if flipped, bottom otherwise
    final radius = size.x / 2 - 20;
    final strokeWidth = 18.0;
    final percentage = (speed / maxSpeed).clamp(0.0, 1.0);

    // Start angle: PI for normal (arc curves up), 0 for flipped (arc curves down)
    final startAngle = flipArc ? 0.0 : math.pi;

    // Draw background arc (gray)
    canvas
      ..setStrokeColor(PdfColors.grey300)
      ..setLineWidth(strokeWidth)
      ..setLineCap(PdfLineCap.round);
    
    _drawArcPath(canvas, centerX, centerY, radius, startAngle, math.pi);
    canvas.strokePath();

    // Draw foreground arc (blue)
    if (percentage > 0) {
      canvas
        ..setStrokeColor(PdfColor.fromHex('#1E3A8A'))
        ..setLineWidth(strokeWidth)
        ..setLineCap(PdfLineCap.round);
      
      _drawArcPath(canvas, centerX, centerY, radius, startAngle, math.pi * percentage);
      canvas.strokePath();
    }
  }

  static void _drawArcPath(PdfGraphics canvas, double cx, double cy, double radius, double startAngle, double sweepAngle) {
    // Approximate arc with line segments
    const segments = 50;
    final angleStep = sweepAngle / segments;
    
    bool first = true;
    for (int i = 0; i <= segments; i++) {
      final angle = startAngle + (angleStep * i);
      final x = cx + radius * math.cos(angle);
      final y = cy + radius * math.sin(angle); // Positive Y - arc goes above center
      
      if (first) {
        canvas.moveTo(x, y);
        first = false;
      } else {
        canvas.lineTo(x, y);
      }
    }
  }

  static pw.Widget _buildApsEventsSection(APSEvents events) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(20),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColors.grey200),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            'APS Events',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Row(
            children: [
              // Donut chart with colored segments
              pw.SizedBox(
                width: 140,
                height: 140,
                child: pw.Stack(
                  alignment: pw.Alignment.center,
                  children: [
                    pw.CustomPaint(
                      size: const PdfPoint(140, 140),
                      painter: (canvas, size) {
                        _drawDonutChart(canvas, size, events);
                      },
                    ),
                    pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text(
                          'Total Events',
                          style: const pw.TextStyle(
                            fontSize: 8,
                            color: PdfColors.grey600,
                          ),
                        ),
                        pw.Text(
                          _formatNumber(events.totalEvents),
                          style: pw.TextStyle(
                            fontSize: 22,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 32),
              // Legend
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Row(
                      children: [
                        pw.Expanded(
                          child: _buildEventLegendItem(
                            color: PdfColor.fromHex('#E53935'),
                            count: events.fatigueEvents,
                            label: 'Fatigue events',
                          ),
                        ),
                        pw.Expanded(
                          child: _buildEventLegendItem(
                            color: PdfColor.fromHex('#7C3AED'),
                            count: events.sleepEvents,
                            label: 'Sleep events',
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 16),
                    pw.Row(
                      children: [
                        pw.Expanded(
                          child: _buildEventLegendItem(
                            color: PdfColor.fromHex('#F59E0B'),
                            count: events.overspeedEvents,
                            label: 'Overspeed events',
                          ),
                        ),
                        pw.Expanded(
                          child: _buildEventLegendItem(
                            color: PdfColor.fromHex('#10B981'),
                            count: events.noFaceEvents,
                            label: 'No-face events',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildEventLegendItem({
    required PdfColor color,
    required int count,
    required String label,
  }) {
    return pw.Row(
      children: [
        pw.Container(
          width: 10,
          height: 10,
          decoration: pw.BoxDecoration(
            color: color,
            borderRadius: pw.BorderRadius.circular(2),
          ),
        ),
        pw.SizedBox(width: 8),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              count.toString(),
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static void _drawDonutChart(PdfGraphics canvas, PdfPoint size, APSEvents events) {
    final centerX = size.x / 2;
    final centerY = size.y / 2;
    final outerRadius = size.x / 2 - 5;
    final innerRadius = outerRadius - 20;

    // If no events, draw a gray ring
    if (events.totalEvents == 0) {
      canvas
        ..setStrokeColor(PdfColors.grey300)
        ..setLineWidth(20)
        ..setLineCap(PdfLineCap.butt);
      _drawFullCircle(canvas, centerX, centerY, outerRadius - 10);
      canvas.strokePath();
      return;
    }

    // Define segments with colors
    final segments = [
      (events.fatigueEvents, PdfColor.fromHex('#E53935')),  // Red
      (events.sleepEvents, PdfColor.fromHex('#7C3AED')),    // Purple
      (events.overspeedEvents, PdfColor.fromHex('#F59E0B')), // Orange
      (events.noFaceEvents, PdfColor.fromHex('#10B981')),   // Green
    ];

    final total = events.totalEvents.toDouble();
    double startAngle = -math.pi / 2; // Start from top

    for (final segment in segments) {
      final value = segment.$1;
      final color = segment.$2;
      
      if (value > 0) {
        final sweepAngle = (value / total) * 2 * math.pi;
        
        // Draw filled arc segment
        canvas.setFillColor(color);
        _drawArcSegment(canvas, centerX, centerY, outerRadius, innerRadius, startAngle, sweepAngle);
        canvas.fillPath();
        
        startAngle += sweepAngle;
      }
    }
  }

  static void _drawFullCircle(PdfGraphics canvas, double cx, double cy, double radius) {
    const segments = 60;
    final angleStep = (2 * math.pi) / segments;
    
    bool first = true;
    for (int i = 0; i <= segments; i++) {
      final angle = angleStep * i;
      final x = cx + radius * math.cos(angle);
      final y = cy + radius * math.sin(angle);
      
      if (first) {
        canvas.moveTo(x, y);
        first = false;
      } else {
        canvas.lineTo(x, y);
      }
    }
  }

  static void _drawArcSegment(PdfGraphics canvas, double cx, double cy, double outerR, double innerR, double startAngle, double sweepAngle) {
    const segments = 30;
    final angleStep = sweepAngle / segments;
    
    // Outer arc (clockwise)
    bool first = true;
    for (int i = 0; i <= segments; i++) {
      final angle = startAngle + (angleStep * i);
      final x = cx + outerR * math.cos(angle);
      final y = cy + outerR * math.sin(angle);
      
      if (first) {
        canvas.moveTo(x, y);
        first = false;
      } else {
        canvas.lineTo(x, y);
      }
    }
    
    // Inner arc (counter-clockwise)
    for (int i = segments; i >= 0; i--) {
      final angle = startAngle + (angleStep * i);
      final x = cx + innerR * math.cos(angle);
      final y = cy + innerR * math.sin(angle);
      canvas.lineTo(x, y);
    }
    
    canvas.closePath();
  }

  static String _formatNumber(int number) {
    if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(number % 1000 == 0 ? 0 : 1)}k';
    }
    return number.toString();
  }

  static pw.Widget _buildTripImagesSection(List<TripImage> tripImages, List<Uint8List> tripImageBytes) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(20),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColors.grey200),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Trip Images',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1B4332'),
            ),
          ),
          pw.SizedBox(height: 16),
          if (tripImageBytes.isEmpty)
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.all(20),
                child: pw.Text(
                  'No images available for this trip',
                  style: const pw.TextStyle(
                    fontSize: 12,
                    color: PdfColors.grey500,
                  ),
                ),
              ),
            )
          else
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
              children: [
                for (int i = 0; i < tripImageBytes.length && i < 4; i++)
                  pw.Container(
                    width: 110,
                    height: 110,
                    decoration: pw.BoxDecoration(
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(color: PdfColors.grey200),
                    ),
                    child: pw.Column(
                      children: [
                        pw.ClipRRect(
                          horizontalRadius: 8,
                          verticalRadius: 8,
                          child: pw.Image(
                            pw.MemoryImage(tripImageBytes[i]),
                            fit: pw.BoxFit.cover,
                            width: 108,
                            height: 85,
                          ),
                        ),
                        pw.Container(
                          width: 108,
                          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          child: pw.Text(
                            i < tripImages.length ? tripImages[i].driverStatus : '',
                            style: const pw.TextStyle(
                              fontSize: 8,
                              color: PdfColors.grey700,
                            ),
                            maxLines: 1,
                            overflow: pw.TextOverflow.clip,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// Download the PDF in web browser
  static Future<void> downloadPdf(TripReport report, String date) async {
    final pdfBytes = await generatePdf(report, date);
    
    final blob = html.Blob([pdfBytes], 'application/pdf');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', 'trip_report_${report.vehicleDetails.vehicleId}_$date.pdf')
      ..click();
    html.Url.revokeObjectUrl(url);
  }
}

/// Dialog to confirm and download Trip Report PDF
class TripReportPdfDialog extends StatefulWidget {
  final TripReport report;
  final String date;

  const TripReportPdfDialog({
    super.key,
    required this.report,
    required this.date,
  });

  static Future<void> show(BuildContext context, {
    required TripReport report,
    required String date,
  }) {
    return showDialog(
      context: context,
      builder: (context) => TripReportPdfDialog(report: report, date: date),
    );
  }

  @override
  State<TripReportPdfDialog> createState() => _TripReportPdfDialogState();
}

class _TripReportPdfDialogState extends State<TripReportPdfDialog> {
  bool _isGenerating = false;
  String? _error;

  Future<void> _generateAndDownloadPdf() async {
    setState(() {
      _isGenerating = true;
      _error = null;
    });

    try {
      await TripReportPdfGenerator.downloadPdf(widget.report, widget.date);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Trip Report PDF downloaded successfully'),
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

  @override
  Widget build(BuildContext context) {
    final details = widget.report.vehicleDetails;
    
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
                  child: const Icon(LucideIcons.fileText, color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Download Trip Report',
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Generate PDF for ${details.vehicleName}',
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

            // Report preview info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _buildPreviewRow('Vehicle ID', details.vehicleId.toString()),
                  const Divider(height: 16),
                  _buildPreviewRow('Vehicle Number', details.vehicleNumber),
                  const Divider(height: 16),
                  _buildPreviewRow('Report Date', widget.date),
                  const Divider(height: 16),
                  _buildPreviewRow('Route', '${details.departure} → ${details.arrival}'),
                  const Divider(height: 16),
                  _buildPreviewRow('Total APS Events', widget.report.apsEvents.totalEvents.toString()),
                ],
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
                    const Icon(LucideIcons.alertCircle, size: 16, color: AppColors.error),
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

  Widget _buildPreviewRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
