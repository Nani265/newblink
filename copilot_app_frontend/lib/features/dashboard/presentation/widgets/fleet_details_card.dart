import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';

class FleetDetailsCard extends StatefulWidget {
  final String fleetName;
  final String? fleetImage;
  final int totalKilometers;
  final int averageSpeed;
  final String dateFilter;
  final Future<void> Function(String)? onDateFilterChanged;

  const FleetDetailsCard({
    super.key,
    required this.fleetName,
    this.fleetImage,
    required this.totalKilometers,
    required this.averageSpeed,
    this.dateFilter = 'This Month',
    this.onDateFilterChanged,
  });

  @override
  State<FleetDetailsCard> createState() => _FleetDetailsCardState();
}

class _FleetDetailsCardState extends State<FleetDetailsCard> {
  late String _selectedFilter;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedFilter = widget.dateFilter;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with title and dropdown
          Row(
            children: [
              Expanded(
                child: Text(
                  'Fleet Details',
                  style: GoogleFonts.instrumentSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _buildDateFilterDropdown(context),
            ],
          ),
          const SizedBox(height: 24),
          // Content row with stats and gauge
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 400;
                final imageWidget = Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: widget.fleetImage != null && widget.fleetImage!.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            widget.fleetImage!,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (context, error, stackTrace) {
                              return const Center(
                                child: Icon(
                                  Icons.image_outlined,
                                  color: Colors.white54,
                                  size: 48,
                                ),
                              );
                            },
                          ),
                        )
                      : const Center(
                          child: Icon(
                            Icons.image_outlined,
                            color: Colors.white54,
                            size: 48,
                          ),
                        ),
                );
                final statsWidget = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatItem(
                      label: 'Fleet Name',
                      value: widget.fleetName,
                      iconPath: 'assets/icons/fleet-name.svg',
                      showDivider: true,
                    ),
                    const SizedBox(height: 16),
                    _buildStatItem(
                      label: 'Average Speed',
                      value: widget.averageSpeed.toString(),
                      unit: 'km/h',
                      iconPath: 'assets/icons/average-speed-2.svg',
                      showDivider: false,
                    ),
                  ],
                );
                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      statsWidget,
                      const SizedBox(height: 16),
                      Expanded(child: imageWidget),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 1, child: statsWidget),
                    const SizedBox(width: 24),
                    Expanded(flex: 1, child: imageWidget),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilterDropdown(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedFilter,
          isDense: true,
          icon: const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: AppColors.textSecondary,
          ),
          style: GoogleFonts.instrumentSans(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
          items: const [
            DropdownMenuItem(value: 'This Month', child: Text('This Month')),
            DropdownMenuItem(value: 'This Week', child: Text('This Week')),
            DropdownMenuItem(value: 'Today', child: Text('Today')),
          ],
          onChanged: (value) async {
            if (value != null) {
              setState(() {
                _selectedFilter = value;
                _isLoading = true;
              });
              if (widget.onDateFilterChanged != null) {
                await widget.onDateFilterChanged!(value);
              }
              if (mounted) {
                setState(() {
                  _isLoading = false;
                });
              }
            }
          },
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required String label,
    required String value,
    String? unit,
    required String iconPath,
    required bool showDivider,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          value,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (unit != null) ...[
                        const SizedBox(width: 4),
                        Text(
                          unit,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            // Icon with light blue background
            Container(
              width: 40,
              height: 40,
              // decoration: BoxDecoration(
              //   color: const Color(0xFFE8EEFF),
              //   borderRadius: BorderRadius.circular(8),
              // ),
              child: Center(
                child: SvgPicture.asset(
                  iconPath,
                  width: 35,
                  height: 35,
                ),
              ),
            ),
          ],
        ),
        if (showDivider) ...[
          const SizedBox(height: 16),
          Container(
            height: 1,
            color: AppColors.divider,
          ),
        ],
      ],
    );
  }

  String _formatNumber(int number) {
    if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(0)},${(number % 1000).toString().padLeft(3, '0')}';
    }
    return number.toString();
  }
}
