import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/trip_report.dart';
import '../bloc/trip_report_cubit.dart';
import '../widgets/trip_report_pdf_generator.dart';

class TripReportPage extends StatelessWidget {
  final int vehicleId;
  final String? initialDate;

  const TripReportPage({
    super.key,
    required this.vehicleId,
    this.initialDate,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => sl<TripReportCubit>()
        ..loadTripReport(vehicleId: vehicleId, date: initialDate),
      child: const TripReportView(),
    );
  }
}

class TripReportView extends StatefulWidget {
  const TripReportView({super.key});

  @override
  State<TripReportView> createState() => _TripReportViewState();
}

class _TripReportViewState extends State<TripReportView> {
  DateTime? _selectedDate;
  bool _dateInitialized = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocConsumer<TripReportCubit, TripReportState>(
        listener: (context, state) {
          // Initialize _selectedDate from cubit state when first loaded
          if (!_dateInitialized && state is TripReportLoaded) {
            setState(() {
              _selectedDate = DateTime.tryParse(state.selectedDate) ?? DateTime.now();
              _dateInitialized = true;
            });
          }
        },
        builder: (context, state) {
          if (state is TripReportLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is TripReportError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    state.message,
                    style: GoogleFonts.inter(color: AppColors.error),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      context.read<TripReportCubit>().refresh();
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final loadedState = state is TripReportLoaded ? state : null;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, loadedState),
                const SizedBox(height: 24),
                if (loadedState != null) ...[
                  _buildVehicleDetailsCard(loadedState.report.vehicleDetails),
                  const SizedBox(height: 24),
                  _buildSpeedGaugesRow(loadedState.report.speedAnalysis),
                  const SizedBox(height: 24),
                  _buildAPSEventsCard(loadedState.report.apsEvents),
                  const SizedBox(height: 24),
                  _buildTripImagesCard(loadedState.report.tripImages),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, TripReportLoaded? state) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Vehicle Trip Report',
          style: GoogleFonts.inter(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        Row(
          children: [
            if (state != null)
              ElevatedButton.icon(
                onPressed: () {
                  TripReportPdfDialog.show(
                    context,
                    report: state.report,
                    date: DateFormat('dd/MM/yyyy').format(_selectedDate ?? DateTime.now()),
                  );
                },
                icon: const Icon(LucideIcons.download, size: 18),
                label: Text(
                  'Download PDF',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            const SizedBox(width: 16),
            _buildDatePicker(context),
          ],
        ),
      ],
    );
  }

  Widget _buildDatePicker(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _selectedDate ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: const ColorScheme.light(
                  primary: AppColors.primary,
                  onPrimary: Colors.white,
                  surface: AppColors.cardBackground,
                  onSurface: AppColors.textPrimary,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null && picked != _selectedDate) {
          setState(() {
            _selectedDate = picked;
          });
          final dateStr = DateFormat('yyyy-MM-dd').format(picked);
          context.read<TripReportCubit>().changeDate(dateStr);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              LucideIcons.calendar,
              size: 18,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              DateFormat('dd/MM/yyyy').format(_selectedDate ?? DateTime.now()),
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleDetailsCard(VehicleDetails details) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Vehicle Details',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vehicle Image
              Container(
                width: 200,
                height: 140,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.background,
                ),
                child: details.vehicleImage != null && details.vehicleImage!.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          details.vehicleImage!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _buildPlaceholderImage();
                          },
                        ),
                      )
                    : _buildPlaceholderImage(),
              ),
              const SizedBox(width: 40),
              // Vehicle Info
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildInfoItem('Vehicle ID', details.vehicleId.toString()),
                          const SizedBox(height: 16),
                          _buildInfoItem('Departure', details.departure),
                          const SizedBox(height: 16),
                          _buildInfoItem('Starting time', details.startTime),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildInfoItem('Vehicle Number', details.vehicleNumber),
                          const SizedBox(height: 16),
                          _buildInfoItem('Arrival', details.arrival),
                          const SizedBox(height: 16),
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

  Widget _buildPlaceholderImage() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.background,
      ),
      child: const Center(
        child: Icon(
          LucideIcons.bus,
          size: 48,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildSpeedGaugesRow(SpeedAnalysis speedAnalysis) {
    return Row(
      children: [
        Expanded(
          child: _buildSpeedGaugeCard(
            title: 'Top Speed',
            speed: speedAnalysis.topSpeed,
            change: speedAnalysis.topSpeedChange,
            gaugeColor: const Color(0xFF1E3A8A),
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: _buildSpeedGaugeCard(
            title: 'Lowest Speed',
            speed: speedAnalysis.lowestSpeed,
            change: speedAnalysis.lowestSpeedChange,
            gaugeColor: const Color(0xFF1E3A8A),
          ),
        ),
      ],
    );
  }

  Widget _buildSpeedGaugeCard({
    required String title,
    required double speed,
    required double change,
    required Color gaugeColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 200,
            height: 130,
            child: CustomPaint(
              painter: SpeedGaugePainter(
                speed: speed,
                maxSpeed: 120,
                gaugeColor: gaugeColor,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${speed.toInt()}km/h',
                    style: GoogleFonts.inter(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                change >= 0 ? LucideIcons.arrowUp : LucideIcons.arrowDown,
                size: 14,
                color: change >= 0 ? AppColors.success : AppColors.error,
              ),
              const SizedBox(width: 4),
              Text(
                '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)}% than last trip',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: change >= 0 ? AppColors.success : AppColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAPSEventsCard(APSEvents events) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'APS Events',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              // Donut Chart
              SizedBox(
                width: 180,
                height: 180,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 50,
                        sections: _buildPieChartSections(events),
                      ),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Total Events',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          events.totalEvents.toString(),
                          style: GoogleFonts.inter(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 48),
              // Legend
              Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildEventLegendItem(
                            color: const Color(0xFFE53935),
                            count: events.fatigueEvents,
                            label: 'Fatigue events',
                          ),
                        ),
                        Expanded(
                          child: _buildEventLegendItem(
                            color: const Color(0xFF7C3AED),
                            count: events.sleepEvents,
                            label: 'Sleep events',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: _buildEventLegendItem(
                            color: const Color(0xFFF59E0B),
                            count: events.overspeedEvents,
                            label: 'Overspeed events',
                          ),
                        ),
                        Expanded(
                          child: _buildEventLegendItem(
                            color: const Color(0xFF10B981),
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

  List<PieChartSectionData> _buildPieChartSections(APSEvents events) {
    // If no events, show a gray placeholder ring
    if (events.totalEvents == 0) {
      return [
        PieChartSectionData(
          color: const Color(0xFFE5E7EB),
          value: 1,
          title: '',
          radius: 25,
        ),
      ];
    }
    
    final sections = <PieChartSectionData>[];
    
    if (events.fatigueEvents > 0) {
      sections.add(PieChartSectionData(
        color: const Color(0xFFE53935),
        value: events.fatigueEvents.toDouble(),
        title: '',
        radius: 25,
      ));
    }
    if (events.sleepEvents > 0) {
      sections.add(PieChartSectionData(
        color: const Color(0xFF7C3AED),
        value: events.sleepEvents.toDouble(),
        title: '',
        radius: 25,
      ));
    }
    if (events.overspeedEvents > 0) {
      sections.add(PieChartSectionData(
        color: const Color(0xFFF59E0B),
        value: events.overspeedEvents.toDouble(),
        title: '',
        radius: 25,
      ));
    }
    if (events.noFaceEvents > 0) {
      sections.add(PieChartSectionData(
        color: const Color(0xFF10B981),
        value: events.noFaceEvents.toDouble(),
        title: '',
        radius: 25,
      ));
    }
    
    return sections;
  }

  Widget _buildEventLegendItem({
    required Color color,
    required int count,
    required String label,
  }) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              count.toString(),
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTripImagesCard(List<TripImage> tripImages) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  LucideIcons.image,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Trip Images',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (tripImages.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.imageOff,
                      size: 48,
                      color: AppColors.textSecondary.withOpacity(0.5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No images available for this trip',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1,
              ),
              itemCount: tripImages.length,
              itemBuilder: (context, index) {
                final image = tripImages[index];
                return _buildTripImageItem(context, image);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTripImageItem(BuildContext context, TripImage image) {
    return GestureDetector(
      onTap: () => _showImageDialog(context, image),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                image.thumbnailUrl.isNotEmpty ? image.thumbnailUrl : image.imageUrl,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: AppColors.background,
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: AppColors.background,
                    child: const Center(
                      child: Icon(
                        LucideIcons.imageOff,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withOpacity(0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Text(
                    image.driverStatus,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showImageDialog(BuildContext context, TripImage image) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 500),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Trip Image',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ClipRRect(
                  child: Image.network(
                    image.imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const SizedBox(
                        height: 300,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox(
                        height: 300,
                        child: Center(
                          child: Icon(LucideIcons.imageOff, size: 48),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status: ${image.driverStatus}',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Captured: ${image.capturedAt}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    if (image.latitude != 0 && image.longitude != 0)
                      Text(
                        '${image.latitude.toStringAsFixed(4)}, ${image.longitude.toStringAsFixed(4)}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Custom painter for the speed gauge
class SpeedGaugePainter extends CustomPainter {
  final double speed;
  final double maxSpeed;
  final Color gaugeColor;

  SpeedGaugePainter({
    required this.speed,
    required this.maxSpeed,
    required this.gaugeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height);
    final radius = size.width / 2 - 10;

    // Background arc (gray)
    final backgroundPaint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi,
      math.pi,
      false,
      backgroundPaint,
    );

    // Foreground arc (colored based on speed)
    final percentage = (speed / maxSpeed).clamp(0.0, 1.0);
    final foregroundPaint = Paint()
      ..color = gaugeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi,
      math.pi * percentage,
      false,
      foregroundPaint,
    );
  }

  @override
  bool shouldRepaint(covariant SpeedGaugePainter oldDelegate) {
    return oldDelegate.speed != speed || oldDelegate.maxSpeed != maxSpeed;
  }
}
