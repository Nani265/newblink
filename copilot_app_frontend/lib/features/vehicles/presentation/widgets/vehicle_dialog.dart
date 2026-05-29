import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/barcode_scanner_dialog.dart';
import '../../../../core/widgets/image_upload_widget.dart';
import '../../data/models/vehicle_model.dart';

enum VehicleDialogMode { add, edit }

/// Simple device info for dropdown
class DeviceInfo {
  final int id;
  final String deviceId;
  final bool isAssigned;

  DeviceInfo({required this.id, required this.deviceId, this.isAssigned = false});
}

/// Fleet owner info for dropdown (admin only)
class FleetOwnerInfo {
  final int id;
  final String name;
  final String email;

  FleetOwnerInfo({required this.id, required this.name, required this.email});
}

class VehicleDialog extends StatefulWidget {
  final VehicleDialogMode mode;
  final VehicleModel? vehicle;
  final Function(Map<String, dynamic>) onSave;
  final bool isAdmin; // Whether current user is admin

  const VehicleDialog({
    super.key,
    required this.mode,
    this.vehicle,
    required this.onSave,
    this.isAdmin = false,
  });

  @override
  State<VehicleDialog> createState() => _VehicleDialogState();
}

class _VehicleDialogState extends State<VehicleDialog> {
  late TextEditingController _nameController;
  late TextEditingController _vehicleNumberController;
  String? _photoFile;
  bool _imageDeleted = false;
  
  // Device selection
  List<DeviceInfo> _availableDevices = [];
  int? _selectedDeviceId;
  bool _loadingDevices = true;

  // Fleet owner selection (admin only)
  List<FleetOwnerInfo> _availableFleetOwners = [];
  int? _selectedOwnerId;
  bool _loadingFleetOwners = true;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.vehicle?.vehicleName ?? '');
    _vehicleNumberController = TextEditingController(text: widget.vehicle?.plateNumber ?? '');
    _photoFile = widget.vehicle?.vehicleImage;
    _selectedDeviceId = widget.vehicle?.deviceId;
    _selectedOwnerId = widget.vehicle?.ownerId;
    _loadDevices();
    if (widget.isAdmin) {
      _loadFleetOwners();
    }
  }

  Future<void> _loadDevices() async {
    try {
      final apiClient = sl<ApiClient>();
      final response = await apiClient.dio.get('/get-devices');
      
      if (response.statusCode == 200) {
        final data = response.data;
        final List<dynamic> deviceList = data['data'] ?? [];
        
        final devices = deviceList.map((d) => DeviceInfo(
          id: d['id'] as int,
          deviceId: d['device_id'] as String? ?? '',
          isAssigned: d['is_assigned'] == true,
        )).toList();
        
        setState(() {
          _availableDevices = devices;
          // Reset selected device if it's not in the list
          if (_selectedDeviceId != null && 
              !devices.any((d) => d.id == _selectedDeviceId)) {
            _selectedDeviceId = null;
          }
          _loadingDevices = false;
        });
      }
    } catch (e) {
      setState(() => _loadingDevices = false);
    }
  }

  Future<void> _loadFleetOwners() async {
    try {
      final apiClient = sl<ApiClient>();
      final response = await apiClient.dio.get('/get-fleet-owners');
      
      if (response.statusCode == 200) {
        final data = response.data;
        final List<dynamic> ownerList = data['data'] ?? [];
        
        final owners = ownerList.map((o) => FleetOwnerInfo(
          id: o['id'] as int,
          name: o['name'] as String? ?? '',
          email: o['email'] as String? ?? '',
        )).toList();
        
        setState(() {
          _availableFleetOwners = owners;
          // Reset selected owner if it's not in the list
          if (_selectedOwnerId != null && 
              !owners.any((o) => o.id == _selectedOwnerId)) {
            _selectedOwnerId = null;
          }
          _loadingFleetOwners = false;
        });
      }
    } catch (e) {
      setState(() => _loadingFleetOwners = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _vehicleNumberController.dispose();
    super.dispose();
  }

  Future<void> _scanDeviceBarcode() async {
    final result = await BarcodeScannerDialog.scan(
      context,
      title: 'Scan Device Barcode',
      subtitle: 'Scan the QR code on the device',
      validateWithBackend: true,
    );

    if (result != null && result.identifier != null) {
      // Find the device in the list by device_id string
      final device = _availableDevices.firstWhere(
        (d) => d.deviceId == result.identifier,
        orElse: () => DeviceInfo(id: -1, deviceId: ''),
      );

      if (device.id != -1) {
        setState(() {
          _selectedDeviceId = device.id;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Device ${result.identifier} selected'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Device ${result.identifier} not found in available devices'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.mode == VehicleDialogMode.edit;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEdit ? 'Editing Vehicle Record' : 'Adding New Vehicle',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildTextField(
              controller: _nameController,
              hint: 'Vehicle Name',
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _vehicleNumberController,
              hint: 'Vehicle Number',
            ),
            const SizedBox(height: 16),
            // Fleet Owner Selection (Admin only)
            if (widget.isAdmin) ...[
              Row(
                children: [
                  Text(
                    'Assign to Fleet Owner',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '*',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_loadingFleetOwners)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _buildFleetOwnerDropdown(),
              const SizedBox(height: 16),
            ],
            // Device Selection Dropdown with Scan option
            Row(
              children: [
                Text(
                  'Assign Device',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                if (_loadingDevices)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                const Spacer(),
                // Scan button
                InkWell(
                  onTap: _scanDeviceBarcode,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.scan, size: 14, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Scan',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildDeviceDropdown(),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'Vehicle Photo',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ImageUploadWidget(
              initialImageUrl: _photoFile,
              uploadType: UploadType.vehicle,
              onImageUploaded: (imageUrl) {
                setState(() {
                  _photoFile = imageUrl;
                });
              },
              onImageDeleted: () {
                setState(() {
                  _photoFile = null;
                  _imageDeleted = true;
                });
              },
              height: 120,
              width: double.infinity,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  isEdit ? 'Update Vehicle Record' : 'Add Vehicle',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
  }) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        style: GoogleFonts.inter(
          fontSize: 14,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildDeviceDropdown() {
    // Don't render dropdown until loading is complete to avoid value mismatch
    if (_loadingDevices) {
      return Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.centerLeft,
        child: Text(
          'Loading devices...',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    
    // Filter to only show unassigned devices OR the current device (for edit mode)
    final unassignedDevices = _availableDevices.where((device) {
      final isCurrentDevice = device.id == widget.vehicle?.deviceId;
      return !device.isAssigned || isCurrentDevice;
    }).toList();
    
    // Ensure value exists in items to prevent assertion error
    final validValue = _selectedDeviceId != null && 
        unassignedDevices.any((d) => d.id == _selectedDeviceId) 
        ? _selectedDeviceId 
        : null;
    
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: validValue,
          isExpanded: true,
          hint: Text(
            _loadingDevices ? 'Loading devices...' : 'Select a device (optional)',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          icon: const Icon(LucideIcons.chevronDown, size: 18),
          items: [
            // Option to unassign device
            DropdownMenuItem<int?>(
              value: null,
              child: Text(
                'No device',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            // Only show unassigned devices (and current device in edit mode)
            ...unassignedDevices.map((device) {
              final isCurrentDevice = device.id == widget.vehicle?.deviceId;
              
              return DropdownMenuItem<int?>(
                value: device.id,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.cpu,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        device.deviceId,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (isCurrentDevice)
                      Text(
                        '(Current)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.primary,
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
          onChanged: (value) {
            setState(() => _selectedDeviceId = value);
          },
        ),
      ),
    );
  }

  Widget _buildFleetOwnerDropdown() {
    if (_loadingFleetOwners) {
      return Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.centerLeft,
        child: Text(
          'Loading fleet owners...',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    
    // Ensure value exists in items to prevent assertion error
    final validValue = _selectedOwnerId != null && 
        _availableFleetOwners.any((o) => o.id == _selectedOwnerId) 
        ? _selectedOwnerId 
        : null;
    
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: validValue,
          isExpanded: true,
          hint: Text(
            'Select a fleet owner',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          icon: const Icon(LucideIcons.chevronDown, size: 18),
          items: _availableFleetOwners.map((owner) {
            return DropdownMenuItem<int?>(
              value: owner.id,
              child: Row(
                children: [
                  Icon(
                    LucideIcons.building2,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      owner.name,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    owner.email,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedOwnerId = value;
            });
          },
        ),
      ),
    );
  }

  void _handleSave() {
    if (_nameController.text.isEmpty || _vehicleNumberController.text.isEmpty) {
      return;
    }

    // Require fleet owner selection for admin
    if (widget.isAdmin && _selectedOwnerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a fleet owner'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final data = {
      'vehicle_name': _nameController.text,
      'plate_number': _vehicleNumberController.text,
      'vehicle_image': _photoFile ?? '',
      'clear_vehicle_image': _imageDeleted && _photoFile == null,
      'device_id': _selectedDeviceId,
      if (widget.isAdmin && _selectedOwnerId != null) 'owner_id': _selectedOwnerId,
    };

    widget.onSave(data);
    Navigator.of(context).pop();
  }
}
