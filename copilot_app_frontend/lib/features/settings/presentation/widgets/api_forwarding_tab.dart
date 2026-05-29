import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';

/// API Forwarding settings tab - Admin only
/// Allows managing API forwarding settings for fleet owners
class ApiForwardingTab extends StatefulWidget {
  const ApiForwardingTab({super.key});

  @override
  State<ApiForwardingTab> createState() => _ApiForwardingTabState();
}

class _ApiForwardingTabState extends State<ApiForwardingTab> {
  List<FleetOwnerApiConfig> _fleetOwners = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFleetOwners();
  }

  Future<void> _loadFleetOwners() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final apiClient = sl<ApiClient>();
      final response = await apiClient.get('/get-fleet-owners-api-config');

      if (response['success'] == true) {
        final data = response['data'] as List<dynamic>? ?? [];
        setState(() {
          _fleetOwners = data
              .map((e) => FleetOwnerApiConfig.fromJson(e as Map<String, dynamic>))
              .toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = response['error'] ?? 'Failed to load fleet owners';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _updateApiForwarding(FleetOwnerApiConfig owner, {
    bool? isApi,
    String? apiUrl,
    int? interval,
    Map<String, String>? customHeaders,
  }) async {
    try {
      final apiClient = sl<ApiClient>();
      final response = await apiClient.put(
        '/users/${owner.id}/api-forwarding',
        data: {
          if (isApi != null) 'is_api': isApi,
          if (apiUrl != null) 'api_url': apiUrl,
          if (interval != null) 'interval': interval,
          if (customHeaders != null) 'custom_headers': customHeaders,
        },
      );

      if (response['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(LucideIcons.check, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Text('API forwarding updated for ${owner.name}'),
                ],
              ),
              backgroundColor: AppColors.success,
            ),
          );
        }
        await _loadFleetOwners();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['error'] ?? 'Failed to update'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showEditDialog(FleetOwnerApiConfig owner) {
    final apiUrlController = TextEditingController(text: owner.apiUrl);
    final intervalController = TextEditingController(text: owner.interval.toString());
    bool isEnabled = owner.isApi;

    // Initialize custom headers list from existing headers
    final List<_HeaderEntry> headerEntries = owner.customHeaders.entries
        .map((e) => _HeaderEntry(
              keyController: TextEditingController(text: e.key),
              valueController: TextEditingController(text: e.value),
            ))
        .toList();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(LucideIcons.settings, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'API Forwarding - ${owner.name}',
                  style: GoogleFonts.inter(fontSize: 18),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 550,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Fleet info
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.building2, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Text(
                          owner.fleetName.isNotEmpty ? owner.fleetName : 'No fleet name',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Icon(LucideIcons.mail, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            owner.email,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Enable toggle
                  SwitchListTile(
                    title: Text(
                      'Enable API Forwarding',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                    ),
                    subtitle: Text(
                      'Forward device data to external API',
                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    value: isEnabled,
                    onChanged: (value) {
                      setDialogState(() => isEnabled = value);
                    },
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 16),

                  // API URL
                  Text(
                    'API URL',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: apiUrlController,
                    decoration: InputDecoration(
                      hintText: 'https://your-api.com/webhook',
                      prefixIcon: const Icon(LucideIcons.link, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabled: isEnabled,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Interval
                  Text(
                    'Interval (seconds)',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Delay before forwarding data (0 = immediate)',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: intervalController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: '0',
                      prefixIcon: const Icon(LucideIcons.timer, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabled: isEnabled,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Custom Headers section
                  Row(
                    children: [
                      Icon(LucideIcons.fileCode, size: 16, color: AppColors.textPrimary),
                      const SizedBox(width: 8),
                      Text(
                        'Custom Headers',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: isEnabled
                            ? () {
                                setDialogState(() {
                                  headerEntries.add(_HeaderEntry(
                                    keyController: TextEditingController(),
                                    valueController: TextEditingController(),
                                  ));
                                });
                              }
                            : null,
                        icon: const Icon(LucideIcons.plus, size: 14),
                        label: Text(
                          'Add Header',
                          style: GoogleFonts.inter(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Add custom HTTP headers sent with each forwarded request (e.g., x-api-key, x-api-secret)',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Header entries
                  ...headerEntries.asMap().entries.map((mapEntry) {
                    final index = mapEntry.key;
                    final entry = mapEntry.value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: entry.keyController,
                              decoration: InputDecoration(
                                hintText: 'Header name',
                                hintStyle: GoogleFonts.inter(fontSize: 12),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                enabled: isEnabled,
                                isDense: true,
                              ),
                              style: GoogleFonts.robotoMono(fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: entry.valueController,
                              decoration: InputDecoration(
                                hintText: 'Header value',
                                hintStyle: GoogleFonts.inter(fontSize: 12),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                enabled: isEnabled,
                                isDense: true,
                              ),
                              style: GoogleFonts.robotoMono(fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: isEnabled
                                ? () {
                                    setDialogState(() {
                                      entry.keyController.dispose();
                                      entry.valueController.dispose();
                                      headerEntries.removeAt(index);
                                    });
                                  }
                                : null,
                            icon: Icon(
                              LucideIcons.trash2,
                              size: 16,
                              color: isEnabled ? AppColors.error : AppColors.textSecondary,
                            ),
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            padding: EdgeInsets.zero,
                            tooltip: 'Remove header',
                          ),
                        ],
                      ),
                    );
                  }),

                  if (headerEntries.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.info, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 8),
                          Text(
                            'No custom headers configured',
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
          actions: [
            TextButton(
              onPressed: () {
                for (final entry in headerEntries) {
                  entry.keyController.dispose();
                  entry.valueController.dispose();
                }
                Navigator.pop(context);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                // Build custom headers map from entries
                final Map<String, String> headers = {};
                for (final entry in headerEntries) {
                  final key = entry.keyController.text.trim();
                  final value = entry.valueController.text.trim();
                  if (key.isNotEmpty) {
                    headers[key] = value;
                  }
                }

                for (final entry in headerEntries) {
                  entry.keyController.dispose();
                  entry.valueController.dispose();
                }

                Navigator.pop(context);
                _updateApiForwarding(
                  owner,
                  isApi: isEnabled,
                  apiUrl: apiUrlController.text.trim(),
                  interval: int.tryParse(intervalController.text) ?? 0,
                  customHeaders: headers,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(LucideIcons.share2, color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'API Data Forwarding',
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Configure data forwarding to external APIs for fleet owners',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _loadFleetOwners,
                icon: const Icon(LucideIcons.refreshCw),
                tooltip: 'Refresh',
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Info banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.info.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.info.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.info, color: AppColors.info),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'When enabled, device telemetry data (GPS, speed, driver status, images) '
                    'will be forwarded to the configured API endpoint in real-time.',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.info,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Content
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            Center(
              child: Column(
                children: [
                  Icon(LucideIcons.alertCircle, size: 48, color: AppColors.error),
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: GoogleFonts.inter(color: AppColors.error),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _loadFleetOwners,
                    icon: const Icon(LucideIcons.refreshCw, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (_fleetOwners.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(LucideIcons.users, size: 48, color: AppColors.textSecondary),
                  const SizedBox(height: 16),
                  Text(
                    'No fleet owners found',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            _buildFleetOwnersList(),
        ],
      ),
    );
  }

  Widget _buildFleetOwnersList() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Table header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    'Fleet Owner',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'API URL',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: Text(
                    'Status',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(width: 100),
              ],
            ),
          ),
          const Divider(height: 1),
          // Table rows
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _fleetOwners.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final owner = _fleetOwners[index];
              return _buildFleetOwnerRow(owner);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFleetOwnerRow(FleetOwnerApiConfig owner) {
    return InkWell(
      onTap: () => _showEditDialog(owner),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Fleet owner info
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    owner.name,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    owner.fleetName.isNotEmpty ? owner.fleetName : owner.email,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            // API URL
            Expanded(
              flex: 2,
              child: Text(
                owner.apiUrl.isNotEmpty ? owner.apiUrl : '-',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: owner.apiUrl.isNotEmpty
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Status
            SizedBox(
              width: 80,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: owner.isApi
                        ? AppColors.success.withOpacity(0.1)
                        : AppColors.textSecondary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    owner.isApi ? 'Enabled' : 'Disabled',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: owner.isApi ? AppColors.success : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
            // Actions
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => _showEditDialog(owner),
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  tooltip: 'Edit',
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                ),
                Switch(
                  value: owner.isApi,
                  onChanged: (value) {
                    if (!value || owner.apiUrl.isNotEmpty) {
                      _updateApiForwarding(owner, isApi: value);
                    } else {
                      _showEditDialog(owner);
                    }
                  },
                  activeColor: AppColors.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderEntry {
  final TextEditingController keyController;
  final TextEditingController valueController;

  _HeaderEntry({
    required this.keyController,
    required this.valueController,
  });
}

class FleetOwnerApiConfig {
  final int id;
  final String name;
  final String email;
  final String fleetName;
  final bool isApi;
  final String apiUrl;
  final int interval;
  final Map<String, String> customHeaders;

  FleetOwnerApiConfig({
    required this.id,
    required this.name,
    required this.email,
    required this.fleetName,
    required this.isApi,
    required this.apiUrl,
    required this.interval,
    this.customHeaders = const {},
  });

  factory FleetOwnerApiConfig.fromJson(Map<String, dynamic> json) {
    final headersRaw = json['custom_headers'];
    final Map<String, String> headers = {};
    if (headersRaw is Map) {
      headersRaw.forEach((key, value) {
        headers[key.toString()] = value.toString();
      });
    }
    return FleetOwnerApiConfig(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fleetName: json['fleet_name'] as String? ?? '',
      isApi: json['is_api'] as bool? ?? false,
      apiUrl: json['api_url'] as String? ?? '',
      interval: json['interval'] as int? ?? 0,
      customHeaders: headers,
    );
  }
}
