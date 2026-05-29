import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';

class DeviceSettingsTab extends StatefulWidget {
  const DeviceSettingsTab({super.key});

  @override
  State<DeviceSettingsTab> createState() => _DeviceSettingsTabState();
}

class _DeviceSettingsTabState extends State<DeviceSettingsTab> {
  final ApiClient _apiClient = sl<ApiClient>();
  
  final _speedLimitController = TextEditingController(text: '120');
  final _overspeedLimitController = TextEditingController(text: '120');
  final _accelerationLimitController = TextEditingController(text: '2');
  final _activationLimitController = TextEditingController(text: '120');
  
  String? _speedLimitError;
  String? _overspeedLimitError;
  String? _accelerationLimitError;
  String? _activationLimitError;
  
  bool _isSaving = false;
  bool _isLoading = true;

  // Speed range: 0-300 km/h
  static const int _minSpeed = 0;
  static const int _maxSpeed = 300;
  
  // Acceleration range: 0-20 m/s²
  static const int _minAcceleration = 0;
  static const int _maxAcceleration = 20;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _speedLimitController.dispose();
    _overspeedLimitController.dispose();
    _accelerationLimitController.dispose();
    _activationLimitController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    try {
      final response = await _apiClient.dio.get('/settings');
      if (response.statusCode == 200 && response.data['success'] == true) {
        final data = response.data['data'];
        final speedLimit = (data['speed_limit'] as num?)?.toDouble() ?? 120;
        final overspeedLimit = (data['overspeed_limit'] as num?)?.toDouble() ?? 120;
        final accelerationLimit = (data['acceleration_limit'] as num?)?.toDouble() ?? 2;
        final activationLimit = (data['activation_limit'] as num?)?.toDouble() ?? 120;
        
        setState(() {
          _speedLimitController.text = speedLimit.toInt().toString();
          _overspeedLimitController.text = overspeedLimit.toInt().toString();
          _accelerationLimitController.text = accelerationLimit.toInt().toString();
          _activationLimitController.text = activationLimit.toInt().toString();
        });
      }
    } catch (e) {
      debugPrint('Failed to load settings: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String? _validateSpeed(String value) {
    if (value.isEmpty) return 'Required';
    final num = int.tryParse(value);
    if (num == null) return 'Enter a valid number';
    if (num < _minSpeed || num > _maxSpeed) {
      return 'Must be between $_minSpeed and $_maxSpeed km/h';
    }
    return null;
  }

  String? _validateAcceleration(String value) {
    if (value.isEmpty) return 'Required';
    final num = int.tryParse(value);
    if (num == null) return 'Enter a valid number';
    if (num < _minAcceleration || num > _maxAcceleration) {
      return 'Must be between $_minAcceleration and $_maxAcceleration m/s²';
    }
    return null;
  }

  bool _validateAll() {
    final speedError = _validateSpeed(_speedLimitController.text);
    final overspeedError = _validateSpeed(_overspeedLimitController.text);
    final accelerationError = _validateAcceleration(_accelerationLimitController.text);
    final activationError = _validateSpeed(_activationLimitController.text);
    
    setState(() {
      _speedLimitError = speedError;
      _overspeedLimitError = overspeedError;
      _accelerationLimitError = accelerationError;
      _activationLimitError = activationError;
    });
    
    return speedError == null && overspeedError == null && 
           accelerationError == null && activationError == null;
  }

  Future<void> _saveSettings() async {
    if (!_validateAll()) return;
    
    setState(() => _isSaving = true);
    
    try {
      final speedValue = double.parse(_speedLimitController.text);
      final overspeedValue = double.parse(_overspeedLimitController.text);
      final accelerationValue = double.parse(_accelerationLimitController.text);
      final activationValue = double.parse(_activationLimitController.text);
      
      final response = await _apiClient.dio.put(
        '/settings',
        data: {
          'speed_limit': speedValue,
          'overspeed_limit': overspeedValue,
          'acceleration_limit': accelerationValue,
          'activation_limit': activationValue,
        },
      );
      
      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Settings saved successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Event Limits',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Configure speed and acceleration thresholds for event detection',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 32),
            _buildInputField(
              label: 'Speed limit',
              hint: 'Enter speed (0-300)',
              suffix: 'km/h',
              controller: _speedLimitController,
              error: _speedLimitError,
              onChanged: (value) {
                setState(() => _speedLimitError = _validateSpeed(value));
              },
            ),
            const SizedBox(height: 24),
            _buildInputField(
              label: 'Overspeed limit',
              hint: 'Enter speed (0-300)',
              suffix: 'km/h',
              controller: _overspeedLimitController,
              error: _overspeedLimitError,
              onChanged: (value) {
                setState(() => _overspeedLimitError = _validateSpeed(value));
              },
            ),
            const SizedBox(height: 24),
            _buildInputField(
              label: 'Acceleration limit',
              hint: 'Enter acceleration (0-20)',
              suffix: 'm/s²',
              controller: _accelerationLimitController,
              error: _accelerationLimitError,
              onChanged: (value) {
                setState(() => _accelerationLimitError = _validateAcceleration(value));
              },
            ),
            const SizedBox(height: 24),
            _buildInputField(
              label: 'Activation limit',
              hint: 'Enter speed (0-300)',
              suffix: 'km/h',
              controller: _activationLimitController,
              error: _activationLimitError,
              onChanged: (value) {
                setState(() => _activationLimitError = _validateSpeed(value));
              },
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(LucideIcons.save, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Save Settings',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required String suffix,
    required TextEditingController controller,
    required String? error,
    required Function(String) onChanged,
  }) {
    final hasError = error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: hasError ? AppColors.error : AppColors.border,
              width: hasError ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: GoogleFonts.inter(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary.withOpacity(0.6),
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  onChanged: onChanged,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(7),
                    bottomRight: Radius.circular(7),
                  ),
                ),
                child: Text(
                  suffix,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const Icon(LucideIcons.alertCircle, size: 14, color: AppColors.error),
                const SizedBox(width: 6),
                Text(
                  error,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
