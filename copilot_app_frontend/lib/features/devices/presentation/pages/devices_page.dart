import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../../core/utils/date_utils.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/secure_qr_code.dart';
import '../../domain/entities/device.dart' as entities;
import '../bloc/device_cubit.dart';
import '../bloc/device_state.dart';
import '../widgets/assign_device_dialog.dart';
import '../widgets/create_device_dialog.dart';
import '../widgets/device_qr_pdf_dialog.dart';

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  final _searchController = TextEditingController();
  String? _selectedStateFilter;
  final Set<int> _selectedDeviceIds = {};
  bool _isSelectionMode = false;

  @override
  void initState() {
    super.initState();
    context.read<DeviceCubit>().loadDevices();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F6FA),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            _buildStatsCards(),
            const SizedBox(height: 20),
            _buildSearchAndFilters(),
            const SizedBox(height: 20),
            Expanded(child: _buildDevicesList()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isSelectionMode ? '${_selectedDeviceIds.length} Selected' : 'Device Management',
              style: GoogleFonts.inter(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isSelectionMode ? 'Select devices to print QR codes' : 'Manage and monitor all devices in the system',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
        Row(
          children: [
            if (_isSelectionMode) ...[
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _isSelectionMode = false;
                    _selectedDeviceIds.clear();
                  });
                },
                icon: const Icon(LucideIcons.x, size: 18),
                label: Text('Cancel', style: GoogleFonts.inter()),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF64748B)),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _selectedDeviceIds.isNotEmpty ? _printSelectedQRCodes : null,
                icon: const Icon(LucideIcons.printer, size: 18),
                label: Text('Print QR (${_selectedDeviceIds.length})', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
              ),
            ] else ...[
              OutlinedButton.icon(
                onPressed: () => setState(() => _isSelectionMode = true),
                icon: const Icon(LucideIcons.qrCode, size: 18),
                label: Text('Print QR', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  side: BorderSide(color: AppColors.primary),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: () => _showCreateDeviceDialog(),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text('Add Device', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  void _printSelectedQRCodes() {
    final state = context.read<DeviceCubit>().state;
    final selectedDevices = state.devices.where((d) => _selectedDeviceIds.contains(d.id)).toList();
    
    if (selectedDevices.isEmpty) return;
    
    DeviceQrPdfDialog.show(context, devices: selectedDevices);
  }

  Widget _buildStatsCards() {
    return BlocBuilder<DeviceCubit, DeviceState>(
      builder: (context, state) {
        final devices = state.devices;
        final total = devices.length;
        final active = devices.where((d) => d.state == entities.DeviceState.active).length;
        final provisioned = devices.where((d) => d.state == entities.DeviceState.provisioned).length;
        final installed = devices.where((d) => d.state == entities.DeviceState.installed).length;
        final assigned = devices.where((d) => d.state == entities.DeviceState.assigned).length;

        return Row(
          children: [
            _buildStatCard('Total Devices', '$total', LucideIcons.cpu, const Color(0xFF3B82F6)),
            const SizedBox(width: 16),
            _buildStatCard('Active', '$active', LucideIcons.activity, const Color(0xFF10B981)),
            const SizedBox(width: 16),
            _buildStatCard('Installed', '$installed', LucideIcons.wrench, const Color(0xFF6366F1)),
            const SizedBox(width: 16),
            _buildStatCard('Assigned', '$assigned', LucideIcons.userCheck, const Color(0xFF8B5CF6)),
            const SizedBox(width: 16),
            _buildStatCard('Provisioned', '$provisioned', LucideIcons.checkCircle, const Color(0xFF0EA5E9)),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: TextField(
            controller: _searchController,
            style: GoogleFonts.inter(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search by device ID...',
              hintStyle: GoogleFonts.inter(color: const Color(0xFF94A3B8)),
              prefixIcon: const Icon(LucideIcons.search, color: Color(0xFF64748B), size: 20),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            ),
            onChanged: (value) {
              context.read<DeviceCubit>().searchDevices(value);
            },
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: _selectedStateFilter,
              hint: Row(
                children: [
                  const Icon(LucideIcons.filter, size: 16, color: Color(0xFF64748B)),
                  const SizedBox(width: 8),
                  Text('Filter by State', style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF64748B))),
                ],
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All States', style: GoogleFonts.inter(fontSize: 14)),
                ),
                ..._getStateFilterOptions(),
              ],
              onChanged: (value) {
                setState(() => _selectedStateFilter = value);
              },
            ),
          ),
        ),
        if (_selectedStateFilter != null) ...[
          const SizedBox(width: 8),
          Material(
            color: const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () {
                setState(() => _selectedStateFilter = null);
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.x, size: 16, color: Color(0xFFEF4444)),
                    const SizedBox(width: 4),
                    Text('Clear', style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFFEF4444), fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(width: 12),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: () {
              setState(() {
                _selectedStateFilter = null;
                _searchController.clear();
              });
              context.read<DeviceCubit>().loadDevices();
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Icon(LucideIcons.refreshCw, size: 20, color: Color(0xFF64748B)),
            ),
          ),
        ),
      ],
    );
  }

  List<DropdownMenuItem<String>> _getStateFilterOptions() {
    final states = [
      ('manufactured', 'Manufactured', const Color(0xFF64748B)),
      ('provisioned', 'Provisioned', const Color(0xFF0EA5E9)),
      ('assigned', 'Assigned', const Color(0xFF8B5CF6)),
      ('installed', 'Installed', const Color(0xFF6366F1)),
      ('active', 'Active', const Color(0xFF10B981)),
      ('suspended', 'Suspended', const Color(0xFFF59E0B)),
      ('decommissioned', 'Decommissioned', const Color(0xFFEF4444)),
    ];

    return states.map((s) {
      return DropdownMenuItem<String>(
        value: s.$1,
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: s.$3,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(s.$2, style: GoogleFonts.inter(fontSize: 14)),
          ],
        ),
      );
    }).toList();
  }

  Widget _buildDevicesList() {
    return BlocBuilder<DeviceCubit, DeviceState>(
      builder: (context, state) {
        if (state.status == DeviceStatus.loading) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF3B82F6)));
        }

        if (state.status == DeviceStatus.failure) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: const Icon(LucideIcons.alertCircle, size: 40, color: Color(0xFFEF4444)),
                ),
                const SizedBox(height: 16),
                Text(
                  state.errorMessage ?? 'Failed to load devices',
                  style: GoogleFonts.inter(fontSize: 16, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => context.read<DeviceCubit>().loadDevices(),
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                  label: Text('Retry', style: GoogleFonts.inter()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3B82F6),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
        }

        // Filter devices by selected state
        var filteredDevices = state.devices;
        if (_selectedStateFilter != null) {
          filteredDevices = state.devices.where((d) {
            return d.state.name == _selectedStateFilter;
          }).toList();
        }

        if (filteredDevices.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: const Icon(LucideIcons.cpu, size: 48, color: Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 20),
                Text(
                  _selectedStateFilter != null ? 'No devices with this state' : 'No devices found',
                  style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                ),
                const SizedBox(height: 8),
                Text(
                  _selectedStateFilter != null ? 'Try selecting a different filter' : 'Create your first device to get started',
                  style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 20),
                if (_selectedStateFilter == null)
                  ElevatedButton.icon(
                    onPressed: () => _showCreateDeviceDialog(),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: Text('Add Device', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3B82F6),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                  ),
              ],
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              // Table Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(flex: 3, child: Text('Device', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('State', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('Type', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('Owner', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)))),
                    Expanded(flex: 2, child: Text('Created', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF64748B)))),
                    const SizedBox(width: 150, child: Text('Actions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)))),
                  ],
                ),
              ),
              // Device List
              Expanded(
                child: ListView.separated(
                  itemCount: filteredDevices.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  itemBuilder: (context, index) {
                    final device = filteredDevices[index];
                    return _buildDeviceRow(device);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDeviceRow(entities.Device device) {
    final stateInfo = _getStateInfo(device.state);
    final isSelected = _selectedDeviceIds.contains(device.id);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      color: isSelected ? AppColors.primary.withOpacity(0.05) : null,
      child: Row(
        children: [
          // Checkbox for selection mode
          if (_isSelectionMode) ...[
            Checkbox(
              value: isSelected,
              onChanged: (value) {
                setState(() {
                  if (value == true) {
                    _selectedDeviceIds.add(device.id);
                  } else {
                    _selectedDeviceIds.remove(device.id);
                  }
                });
              },
              activeColor: AppColors.primary,
            ),
            const SizedBox(width: 8),
          ],
          // Device ID with icon
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(LucideIcons.cpu, color: Color(0xFF3B82F6), size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    device.deviceId,
                    style: GoogleFonts.robotoMono(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          // State Badge
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: stateInfo.color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: stateInfo.color.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(stateInfo.icon, size: 12, color: stateInfo.color),
                    const SizedBox(width: 6),
                    Text(
                      stateInfo.label,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: stateInfo.color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Device Type
          Expanded(
            flex: 2,
            child: Text(
              device.deviceType,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1E293B),
              ),
            ),
          ),
          // Owner - Show assigned status clearly
          Expanded(
            flex: 2,
            child: device.ownerId > 0
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.user, size: 14, color: Color(0xFF64748B)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          device.ownerName?.trim().isNotEmpty == true 
                              ? device.ownerName! 
                              : 'Owner #${device.ownerId}',
                          style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF1E293B)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Text(
                    'Not Assigned',
                    style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF94A3B8), fontStyle: FontStyle.italic),
                  ),
          ),
          // Created Date (IST)
          Expanded(
            flex: 2,
            child: Text(
              DateFormat('MMM dd, yyyy').format(AppDateUtils.toIST(device.createdAt)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF64748B)),
            ),
          ),
          // Actions
          SizedBox(
            width: 150,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionButton(
                  icon: LucideIcons.qrCode,
                  tooltip: 'Show QR Code',
                  color: const Color(0xFF8B5CF6),
                  onPressed: () => _showDeviceQR(device),
                ),
                // Assign button - disabled if already assigned (must unassign first)
                if (device.ownerId > 0)
                  Tooltip(
                    message: 'Unassign first to reassign',
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      child: Icon(LucideIcons.link, size: 16, color: const Color(0xFF94A3B8).withOpacity(0.5)),
                    ),
                  )
                else
                  _buildActionButton(
                    icon: LucideIcons.link,
                    tooltip: 'Assign to User',
                    color: const Color(0xFF3B82F6),
                    onPressed: () => _showAssignDialog(device.id, device.deviceId),
                  ),
                if (device.ownerId > 0)
                  _buildActionButton(
                    icon: LucideIcons.unlink,
                    tooltip: 'Unassign',
                    color: const Color(0xFFF59E0B),
                    onPressed: () => _confirmUnassign(device.id),
                  ),
                _buildActionButton(
                  icon: LucideIcons.trash2,
                  tooltip: 'Delete',
                  color: const Color(0xFFEF4444),
                  onPressed: () => _confirmDelete(device.id),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }

  ({String label, Color color, IconData icon}) _getStateInfo(entities.DeviceState state) {
    switch (state) {
      case entities.DeviceState.manufactured:
        return (label: 'Manufactured', color: const Color(0xFF64748B), icon: LucideIcons.package);
      case entities.DeviceState.provisioned:
        return (label: 'Provisioned', color: const Color(0xFF0EA5E9), icon: LucideIcons.checkCircle);
      case entities.DeviceState.assigned:
        return (label: 'Assigned', color: const Color(0xFF8B5CF6), icon: LucideIcons.userCheck);
      case entities.DeviceState.installed:
        return (label: 'Installed', color: const Color(0xFF6366F1), icon: LucideIcons.wrench);
      case entities.DeviceState.active:
        return (label: 'Active', color: const Color(0xFF10B981), icon: LucideIcons.activity);
      case entities.DeviceState.suspended:
        return (label: 'Suspended', color: const Color(0xFFF59E0B), icon: LucideIcons.pauseCircle);
      case entities.DeviceState.decommissioned:
        return (label: 'Decommissioned', color: const Color(0xFFEF4444), icon: LucideIcons.xCircle);
      case entities.DeviceState.created:
        return (label: 'Created', color: const Color(0xFF94A3B8), icon: LucideIcons.plus);
    }
  }

  Color _getDeviceTypeColor(String type) {
    switch (type.toUpperCase()) {
      case 'DM':
      case 'DC':
        return const Color(0xFF3B82F6);
      case 'GPS':
        return const Color(0xFF10B981);
      case 'CAM':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF64748B);
    }
  }

  void _showCreateDeviceDialog() {
    CreateDeviceDialog.show(context);
  }

  void _showAssignDialog(int deviceId, String deviceName) {
    AssignDeviceDialog.show(
      context,
      deviceId: deviceId,
      deviceName: deviceName,
    );
  }

  void _showDeviceQR(entities.Device device) {
    SecureQrDialog.show(
      context,
      title: 'Device QR Code',
      subtitle: device.deviceId,
      type: 'device',
      identifier: device.deviceId,
    );
  }

  Future<void> _confirmUnassign(int id) async {
    final cubit = context.read<DeviceCubit>();
    final info = await cubit.getUnassignDeviceInfo(id);
    
    if (info == null) return;
    if (!mounted) return;

    String contentText = 'Are you sure you want to unassign this device from its owner?';
    
    if (info.hasLinkedVehicle && info.linkedVehicle != null) {
      contentText = 'Warning: This device is currently linked to vehicle "${info.linkedVehicle!.name}" (${info.linkedVehicle!.plateNumber}).\n\n'
          'Unassigning will:\n'
          '• Detach the device from the vehicle\n'
          '• Stop tracking for this vehicle\n'
          '• Remove the device from the fleet owner\n\n'
          'The device will return to the available devices list.';
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                info.hasLinkedVehicle ? LucideIcons.alertTriangle : LucideIcons.unlink,
                color: const Color(0xFFF59E0B),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Text('Unassign Device', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600)),
          ],
        ),
        content: Text(contentText, style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF64748B), height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: GoogleFonts.inter(color: const Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () {
              cubit.unassignDevice(id);
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(info.hasLinkedVehicle 
                    ? 'Device unassigned and detached from vehicle'
                    : 'Device unassigned successfully'),
                  backgroundColor: const Color(0xFF10B981),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('Unassign', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(LucideIcons.trash2, color: Color(0xFFEF4444), size: 20),
            ),
            const SizedBox(width: 12),
            Text('Delete Device', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600)),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete this device? This action cannot be undone.',
          style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF64748B), height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: GoogleFonts.inter(color: const Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () {
              context.read<DeviceCubit>().deleteDevice(id);
              Navigator.pop(dialogContext);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('Delete', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
