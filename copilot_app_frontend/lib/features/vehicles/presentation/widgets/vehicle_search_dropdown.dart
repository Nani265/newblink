import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/vehicle_model.dart';
import '../bloc/vehicles_cubit.dart';
import '../bloc/vehicles_state.dart';

class VehicleSearchDropdown extends StatefulWidget {
  final Function(VehicleModel)? onVehicleSelected;

  const VehicleSearchDropdown({
    super.key,
    this.onVehicleSelected,
  });

  @override
  State<VehicleSearchDropdown> createState() => _VehicleSearchDropdownState();
}

class _VehicleSearchDropdownState extends State<VehicleSearchDropdown> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _isDropdownOpen = false;
  String _localSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _removeOverlay();
    _searchController.dispose();
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) {
      // Delay removal to allow tap events on dropdown items to register first
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && !_focusNode.hasFocus) {
          _removeOverlay();
        }
      });
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null) return;

    _overlayEntry = _createOverlayEntry();
    Overlay.of(context).insert(_overlayEntry!);
    setState(() {
      _isDropdownOpen = true;
    });
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted) {
      setState(() {
        _isDropdownOpen = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    // Update local search query for dropdown filtering (don't update table)
    setState(() {
      _localSearchQuery = value;
    });
    
    if (value.isNotEmpty) {
      _showOverlay();
      _overlayEntry?.markNeedsBuild();
    } else {
      _removeOverlay();
      // Clear table filter when search is empty
      context.read<VehiclesCubit>().search('');
    }
  }

  void _onSearchSubmitted(String value) {
    // Only filter the table when Enter is pressed
    _removeOverlay();
    context.read<VehiclesCubit>().search(value);
  }

  void _onVehicleSelected(VehicleModel vehicle) {
    _searchController.text = vehicle.plateNumber.isNotEmpty 
        ? vehicle.plateNumber 
        : vehicle.vehicleName;
    _removeOverlay();
    widget.onVehicleSelected?.call(vehicle);
  }

  List<VehicleModel> _getMatchingVehicles() {
    if (_localSearchQuery.isEmpty) return [];
    
    // Get vehicles directly from cubit state (always up-to-date)
    final state = context.read<VehiclesCubit>().state;
    final allVehicles = state.vehicles;
    
    final searchLower = _localSearchQuery.toLowerCase();
    return allVehicles.where((vehicle) {
      final codeMatch = vehicle.vehicleCode.toLowerCase().contains(searchLower);
      final plateMatch = vehicle.plateNumber.toLowerCase().contains(searchLower);
      final nameMatch = vehicle.vehicleName.toLowerCase().contains(searchLower);
      return codeMatch || plateMatch || nameMatch;
    }).take(5).toList();
  }

  Map<int, VehicleStatusInfo> _getVehicleStatuses() {
    return context.read<VehiclesCubit>().state.vehicleStatuses;
  }

  OverlayEntry _createOverlayEntry() {
    final renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;

    return OverlayEntry(
      builder: (overlayContext) {
        final matchingVehicles = _getMatchingVehicles();
        final vehicleStatuses = _getVehicleStatuses();
        
        if (_localSearchQuery.isEmpty) {
          return const SizedBox.shrink();
        }

        return Positioned(
          width: size.width,
          child: CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            offset: Offset(0, size.height + 4),
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(12),
              color: AppColors.cardBackground,
              child: matchingVehicles.isEmpty
                  ? Container(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No vehicles found',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  : Container(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: matchingVehicles.length,
                        itemBuilder: (ctx, index) {
                          final vehicle = matchingVehicles[index];
                          return _buildVehicleItem(vehicle, vehicleStatuses);
                        },
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildVehicleItem(VehicleModel vehicle, Map<int, VehicleStatusInfo> vehicleStatuses) {
    final statusInfo = vehicleStatuses[vehicle.id];
    final isRunning = statusInfo?.isRunning ?? (vehicle.isActive == 1);

    return InkWell(
      onTap: () => _onVehicleSelected(vehicle),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Vehicle Image
            Container(
              width: 60,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: AppColors.background,
              ),
              clipBehavior: Clip.antiAlias,
              child: vehicle.vehicleImage.isNotEmpty
                  ? Image.network(
                      vehicle.vehicleImage,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        LucideIcons.truck,
                        size: 24,
                        color: AppColors.textSecondary,
                      ),
                    )
                  : const Icon(
                      LucideIcons.truck,
                      size: 24,
                      color: AppColors.textSecondary,
                    ),
            ),
            const SizedBox(width: 12),
            // Vehicle Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Badge
                  _buildStatusBadge(isRunning),
                  const SizedBox(height: 4),
                  // Vehicle Number
                  Text(
                    vehicle.plateNumber.isNotEmpty 
                        ? vehicle.plateNumber 
                        : vehicle.vehicleName,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  // Vehicle ID (Code)
                  Text(
                    'Vehicle ID: ${vehicle.vehicleCode.isNotEmpty ? vehicle.vehicleCode : vehicle.id.toString()}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            // Arrow Icon
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                LucideIcons.arrowRight,
                size: 16,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(bool isRunning) {
    final backgroundColor = isRunning
        ? AppColors.success.withValues(alpha: 0.1)
        : AppColors.error.withValues(alpha: 0.1);
    final textColor = isRunning ? AppColors.success : AppColors.error;
    final text = isRunning ? 'Running' : 'Idle';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: textColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _isDropdownOpen ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            const SizedBox(width: 12),
            const Icon(
              LucideIcons.search,
              size: 18,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _focusNode,
                onChanged: _onSearchChanged,
                onSubmitted: _onSearchSubmitted,
                textInputAction: TextInputAction.search,
                cursorColor: AppColors.primary,
                decoration: InputDecoration(
                  hintText: 'Search Vehicles',
                  hintStyle: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
