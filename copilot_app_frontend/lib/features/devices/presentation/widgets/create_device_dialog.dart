import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/user_search_model.dart';
import '../bloc/device_cubit.dart';
import '../bloc/device_state.dart';

class CreateDeviceDialog extends StatefulWidget {
  final DeviceCubit deviceCubit;

  const CreateDeviceDialog({
    super.key,
    required this.deviceCubit,
  });

  static Future<void> show(BuildContext context) {
    final deviceCubit = context.read<DeviceCubit>();
    // Load fleet owners when dialog opens
    deviceCubit.loadFleetOwners();
    return showDialog(
      context: context,
      builder: (dialogContext) => BlocProvider.value(
        value: deviceCubit,
        child: CreateDeviceDialog(deviceCubit: deviceCubit),
      ),
    );
  }

  @override
  State<CreateDeviceDialog> createState() => _CreateDeviceDialogState();
}

class _CreateDeviceDialogState extends State<CreateDeviceDialog> {
  final _formKey = GlobalKey<FormState>();
  String _selectedDeviceType = 'DC';
  UserSearchResult? _selectedOwner;
  bool _hasSubmitted = false;

  final List<Map<String, dynamic>> _deviceTypes = [
    {'value': 'DC', 'label': 'DC (Dash Camera)', 'icon': Icons.videocam},
    {'value': 'GPS', 'label': 'GPS Tracker', 'icon': Icons.gps_fixed},
    {'value': 'CAM', 'label': 'Camera', 'icon': Icons.camera_alt},
  ];

  @override
  Widget build(BuildContext context) {
    return BlocListener<DeviceCubit, DeviceState>(
      listener: (context, state) {
        if (!_hasSubmitted) return; // Don't react until form is submitted
        
        if (!state.isCreating && state.errorMessage == null) {
          // Success - close dialog
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Device created successfully'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state.errorMessage != null) {
          _hasSubmitted = false; // Reset so user can try again
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      child: AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.add_circle_outline,
                color: Color(0xFF3B82F6),
              ),
            ),
            const SizedBox(width: 12),
            const Text('Create New Device'),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Device Type',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF374151),
                  ),
                ),
                const SizedBox(height: 8),
                ...(_deviceTypes.map((type) => RadioListTile<String>(
                      title: Row(
                        children: [
                          Icon(type['icon'] as IconData, size: 20),
                          const SizedBox(width: 8),
                          Text(type['label'] as String),
                        ],
                      ),
                      value: type['value'] as String,
                      groupValue: _selectedDeviceType,
                      onChanged: (value) {
                        setState(() {
                          _selectedDeviceType = value!;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ))),
                const SizedBox(height: 16),
                const Text(
                  'Fleet Owner',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF374151),
                  ),
                ),
                const SizedBox(height: 8),
                BlocBuilder<DeviceCubit, DeviceState>(
                  builder: (context, state) {
                    if (state.isLoadingFleetOwners) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    
                    if (state.fleetOwners.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'No fleet owners available',
                          style: TextStyle(color: Colors.grey),
                        ),
                      );
                    }
                    
                    return DropdownButtonFormField<UserSearchResult>(
                      value: _selectedOwner,
                      decoration: InputDecoration(
                        hintText: 'Select fleet owner',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      items: state.fleetOwners.map((owner) {
                        return DropdownMenuItem<UserSearchResult>(
                          value: owner,
                          child: Text('${owner.name} (${owner.email})'),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedOwner = value;
                        });
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'Please select a fleet owner';
                        }
                        return null;
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          BlocBuilder<DeviceCubit, DeviceState>(
            builder: (context, state) {
              return ElevatedButton(
                onPressed: state.isCreating ? null : _createDevice,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                ),
                child: state.isCreating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Create Device'),
              );
            },
          ),
        ],
      ),
    );
  }

  void _createDevice() {
    if (_formKey.currentState!.validate() && _selectedOwner != null) {
      setState(() {
        _hasSubmitted = true;
      });
      context.read<DeviceCubit>().createDevice(
            deviceType: _selectedDeviceType,
            ownerId: _selectedOwner!.id,
          );
    }
  }
}
