import 'dart:typed_data';
import 'dart:html' as html;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/entities/driver_trip_report.dart';

class DriverTripReportPdfGenerator {
  static Future<Uint8List> generatePdf(DriverTripReport report, String date) async {
    final pdf = pw.Document();

    // Load logo image
    Uint8List? logoBytes;
    try {
      final logoData = await rootBundle.load('assets/images/logo-black.png');
      logoBytes = logoData.buffer.asUint8List();
    } catch (e) {
      debugPrint('Could not load logo: $e');
    }

    // Load driver image from network
    Uint8List? driverImageBytes;
    final driverImageUrl = report.driverDetails.driverImage;
    if (driverImageUrl != null && driverImageUrl.isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(driverImageUrl));
        if (response.statusCode == 200) {
          driverImageBytes = response.bodyBytes;
        }
      } catch (e) {
        debugPrint('Could not load driver image: $e');
      }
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
            
            // Driver Details Section
            _buildDriverDetailsSection(report.driverDetails, driverImageBytes),
            pw.SizedBox(height: 24),
            
            // Vehicle Details Section (if assigned)
            if (report.vehicleDetails.vehicleId > 0) ...[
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
            ] else
              _buildNoVehicleSection(),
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
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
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

  static pw.Widget _buildDriverDetailsSection(DriverDetails driver, Uint8List? driverImageBytes) {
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
            'Driver Details',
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
              // Driver Image
              pw.Container(
                width: 100,
                height: 100,
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: driverImageBytes != null
                    ? pw.ClipRRect(
                        horizontalRadius: 8,
                        verticalRadius: 8,
                        child: pw.Image(
                          pw.MemoryImage(driverImageBytes),
                          fit: pw.BoxFit.cover,
                          width: 100,
                          height: 100,
                        ),
                      )
                    : pw.Center(
                        child: pw.Text(
                          'No Image',
                          style: const pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.grey500,
                          ),
                        ),
                      ),
              ),
              pw.SizedBox(width: 24),
              // Driver Info
              pw.Expanded(
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildInfoItem('Driver ID', driver.driverId.toString()),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Phone', driver.driverPhone),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildInfoItem('Driver Name', driver.driverName),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Licence', driver.licenceNumber ?? ''),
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

  static pw.Widget _buildVehicleDetailsSection(VehicleDetails vehicle, Uint8List? vehicleImageBytes) {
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
                          'No Image',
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
                          _buildInfoItem('Vehicle ID', vehicle.vehicleId.toString()),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Departure', vehicle.departure),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Start Time', vehicle.startTime),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildInfoItem('Vehicle Number', vehicle.vehicleNumber),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('Arrival', vehicle.arrival),
                          pw.SizedBox(height: 12),
                          _buildInfoItem('End Time', vehicle.endTime),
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

  static pw.Widget _buildNoVehicleSection() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(40),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColors.grey200),
      ),
      child: pw.Center(
        child: pw.Column(
          children: [
            pw.Text(
              'No Vehicle Assigned',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey600,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'This driver is not currently assigned to any vehicle.',
              style: const pw.TextStyle(
                fontSize: 12,
                color: PdfColors.grey500,
              ),
            ),
          ],
        ),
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
          ),
        ),
        pw.SizedBox(width: 16),
        pw.Expanded(
          child: _buildSpeedGaugeCard(
            title: 'Lowest Speed',
            speed: speedAnalysis.lowestSpeed,
            change: speedAnalysis.lowestSpeedChange,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildSpeedGaugeCard({
    required String title,
    required double speed,
    required double change,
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
                _drawSemiCircleGauge(canvas, size, speed, 120);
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

  static void _drawSemiCircleGauge(PdfGraphics canvas, PdfPoint size, double speed, double maxSpeed) {
    final centerX = size.x / 2;
    final centerY = 5.0;
    final radius = size.x / 2 - 20;
    final strokeWidth = 18.0;
    final percentage = (speed / maxSpeed).clamp(0.0, 1.0);

    final startAngle = 0.0;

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
    const segments = 50;
    final angleStep = sweepAngle / segments;
    
    bool first = true;
    for (int i = 0; i <= segments; i++) {
      final angle = startAngle + (angleStep * i);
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

  static Future<void> downloadPdf(DriverTripReport report, String date) async {
    final pdfBytes = await generatePdf(report, date);
    
    final blob = html.Blob([pdfBytes], 'application/pdf');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', 'driver_trip_report_${report.driverDetails.driverId}_$date.pdf')
      ..click();
    html.Url.revokeObjectUrl(url);
  }
}
