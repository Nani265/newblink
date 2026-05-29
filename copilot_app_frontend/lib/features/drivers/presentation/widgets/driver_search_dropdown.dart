import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/driver_model.dart';
import '../bloc/drivers_cubit.dart';

class DriverSearchDropdown extends StatefulWidget {
  final Function(DriverModel)? onDriverSelected;

  const DriverSearchDropdown({
    super.key,
    this.onDriverSelected,
  });

  @override
  State<DriverSearchDropdown> createState() => _DriverSearchDropdownState();
}

class _DriverSearchDropdownState extends State<DriverSearchDropdown> {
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
    setState(() {
      _localSearchQuery = value;
    });
    
    if (value.isNotEmpty) {
      _showOverlay();
      _overlayEntry?.markNeedsBuild();
    } else {
      _removeOverlay();
      context.read<DriversCubit>().search('');
    }
  }

  void _onSearchSubmitted(String value) {
    _removeOverlay();
    context.read<DriversCubit>().search(value);
  }

  void _onDriverSelected(DriverModel driver) {
    _searchController.text = driver.name;
    _removeOverlay();
    widget.onDriverSelected?.call(driver);
  }

  List<DriverModel> _getMatchingDrivers() {
    if (_localSearchQuery.isEmpty) return [];
    
    final state = context.read<DriversCubit>().state;
    final allDrivers = state.drivers;
    
    final searchLower = _localSearchQuery.toLowerCase();
    return allDrivers.where((driver) {
      final nameMatch = driver.name.toLowerCase().contains(searchLower);
      final phoneMatch = driver.phone.toLowerCase().contains(searchLower);
      final idMatch = driver.id.toString().contains(searchLower);
      final licenceMatch = (driver.licenceNumber ?? '').toLowerCase().contains(searchLower);
      return nameMatch || phoneMatch || idMatch || licenceMatch;
    }).take(5).toList();
  }

  Map<int, String> _getDriverStatuses() {
    return context.read<DriversCubit>().state.driverStatuses;
  }

  OverlayEntry _createOverlayEntry() {
    final renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;

    return OverlayEntry(
      builder: (overlayContext) {
        final matchingDrivers = _getMatchingDrivers();
        final driverStatuses = _getDriverStatuses();
        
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
              child: matchingDrivers.isEmpty
                  ? Container(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No drivers found',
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
                        itemCount: matchingDrivers.length,
                        itemBuilder: (ctx, index) {
                          final driver = matchingDrivers[index];
                          return _buildDriverItem(driver, driverStatuses);
                        },
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDriverItem(DriverModel driver, Map<int, String> driverStatuses) {
    final driverStatus = driverStatuses[driver.id];
    final isRunning = driverStatus == 'Running' || driver.isActive;

    return InkWell(
      onTap: () => _onDriverSelected(driver),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Driver Image
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: AppColors.background,
              ),
              clipBehavior: Clip.antiAlias,
              child: driver.image != null && driver.image!.isNotEmpty
                  ? Image.network(
                      driver.image!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        LucideIcons.user,
                        size: 24,
                        color: AppColors.textSecondary,
                      ),
                    )
                  : const Icon(
                      LucideIcons.user,
                      size: 24,
                      color: AppColors.textSecondary,
                    ),
            ),
            const SizedBox(width: 12),
            // Driver Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Badge
                  _buildStatusBadge(isRunning),
                  const SizedBox(height: 4),
                  // Driver Name
                  Text(
                    driver.name,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  // Driver Phone or License Number
                  Text(
                    driver.licenceNumber != null && driver.licenceNumber!.isNotEmpty
                        ? driver.licenceNumber!
                        : driver.phone,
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
                  hintText: 'Search Drivers',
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
