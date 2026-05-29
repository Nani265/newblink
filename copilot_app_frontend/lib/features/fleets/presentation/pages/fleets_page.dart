import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/success_dialog.dart';
import '../widgets/add_fleet_dialog.dart';
import '../widgets/edit_fleet_dialog.dart';
import '../widgets/fleet_card.dart';
import '../../../drivers/presentation/widgets/delete_dialog.dart';

class FleetsPage extends StatefulWidget {
  final void Function(int fleetId, String fleetName)? onViewFleet;

  const FleetsPage({super.key, this.onViewFleet});

  @override
  State<FleetsPage> createState() => _FleetsPageState();
}

class _FleetsPageState extends State<FleetsPage> {
  final ApiClient _apiClient = sl<ApiClient>();
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _fleets = [];
  List<Map<String, dynamic>> _filteredFleets = [];
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadFleets();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
      _filterFleets();
    });
  }

  void _filterFleets() {
    if (_searchQuery.isEmpty) {
      _filteredFleets = _fleets;
    } else {
      _filteredFleets = _fleets.where((fleet) {
        final name = (fleet['name'] as String).toLowerCase();
        final fleetId = (fleet['fleetId'] as String).toLowerCase();
        final email = (fleet['email'] as String?)?.toLowerCase() ?? '';
        return name.contains(_searchQuery) ||
            fleetId.contains(_searchQuery) ||
            email.contains(_searchQuery);
      }).toList();
    }
  }

  Future<void> _loadFleets() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _apiClient.dio.get('/get-fleets');
      
      if (response.statusCode == 200) {
        final data = response.data;
        final List<dynamic> fleetList = data['data'] ?? [];
        
        setState(() {
          _fleets = fleetList.map((f) => {
            'id': f['id'] ?? 0,
            'name': f['name'] ?? f['first_name'] ?? 'Unknown',
            'fleetId': '${f['id'] ?? 0}'.padLeft(3, '0'),
            'phone': f['phone'] ?? '',
            'email': f['email'] ?? '',
            'image': f['image'] ?? f['logo'] ?? null,
            'totalKilometers': (f['total_kilometers'] ?? 0).toDouble(),
            'apsScore': (f['aps_score'] ?? 0).toDouble(),
            'subscriptionStatus': f['status'] == 1 ? 'Active' : 'Inactive',
            'vehicleCount': f['vehicle_count'] ?? 0,
            'driverCount': f['driver_count'] ?? 0,
          }).toList();
          _filterFleets();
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

  /// Creates a fleet and returns error message if failed, null if successful
  Future<String?> _createFleet(Map<String, String> data) async {
    try {
      // Create fleet owner via signup endpoint
      final response = await _apiClient.dio.post(
        '/auth/signup',
        data: {
          'first_name': data['first_name'],
          'last_name': data['last_name'],
          'email': data['email'],
          'password': data['password'],
          'role': 'fleet_owner',
          'fleet_name': data['fleet_name'],
          'phone': data['phone'],
          'image': data['image'],
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Success
        if (mounted) {
          SuccessDialog.show(
            context,
            type: SuccessType.added,
            entityName: 'Fleet',
            buttonText: 'View Fleets',
          );
          _loadFleets(); // Refresh list
        }
        return null; // No error
      }
      return 'Failed to create fleet';
    } on DioException catch (e) {
      // Extract error message from response
      final responseData = e.response?.data;
      if (responseData is Map<String, dynamic>) {
        final message = responseData['message'] ?? responseData['error'];
        if (message != null) {
          return message.toString();
        }
      }
      return e.message ?? 'Failed to create fleet';
    } catch (e) {
      return 'Failed to create fleet: $e';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with Add button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Fleets',
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _showAddFleetDialog,
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: Text(
                    'Add Fleet',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Search bar
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search fleet owner by name, ID, or email...',
                  hintStyle: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                  prefixIcon: Icon(
                    LucideIcons.search,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            LucideIcons.x,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: _buildContent(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.alertCircle, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              'Failed to load fleets',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _loadFleets,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_fleets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.building2, size: 64, color: AppColors.textSecondary.withOpacity(0.5)),
            const SizedBox(height: 16),
            Text(
              'No fleets yet',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Click "Add Fleet" to create your first fleet owner',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    if (_filteredFleets.isEmpty && _searchQuery.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.searchX, size: 64, color: AppColors.textSecondary.withOpacity(0.5)),
            const SizedBox(height: 16),
            Text(
              'No results found',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try searching with a different term',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return _buildFleetGrid();
  }

  void _showDeleteDialog(Map<String, dynamic> fleet) {
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        onDelete: () => _deleteFleet(fleet),
      ),
    );
  }

  Future<void> _deleteFleet(Map<String, dynamic> fleet) async {
    try {
      final response = await _apiClient.dio.delete('/delete-fleet/${fleet['id']}');
      if (response.statusCode == 200 && mounted) {
        setState(() {
          _fleets.removeWhere((f) => f['id'] == fleet['id']);
          _filterFleets();
        });
        SuccessDialog.show(
          context,
          type: SuccessType.deleted,
          entityName: 'Fleet',
          buttonText: 'View Fleets',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete fleet: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAddFleetDialog() {
    AddFleetDialog.show(
      context,
      onSave: _createFleet,
    );
  }

  Widget _buildFleetGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate number of columns based on width
        int crossAxisCount = 3;
        if (constraints.maxWidth < 900) {
          crossAxisCount = 2;
        }
        if (constraints.maxWidth < 600) {
          crossAxisCount = 1;
        }

        return GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 24,
            mainAxisSpacing: 24,
            childAspectRatio: 1.1,
          ),
          itemCount: _filteredFleets.length,
          itemBuilder: (context, index) {
            final fleet = _filteredFleets[index];
            return FleetCard(
              name: fleet['name'] as String,
              fleetId: fleet['fleetId'] as String,
              imageUrl: fleet['image'] as String?,
              totalKilometers: fleet['totalKilometers'] as double,
              apsScore: fleet['apsScore'] as double,
              subscriptionStatus: fleet['subscriptionStatus'] as String,
              vehicleCount: fleet['vehicleCount'] as int,
              driverCount: fleet['driverCount'] as int,
              onEdit: () => _showEditDialog(index, fleet),
              onDelete: () => _showDeleteDialog(fleet),
              onNavigate: () {
                widget.onViewFleet?.call(
                  fleet['id'] as int,
                  fleet['name'] as String,
                );
              },
            );
          },
        );
      },
    );
  }

  void _showEditDialog(int index, Map<String, dynamic> fleet) {
    EditFleetDialog.show(
      context,
      name: fleet['name'] as String?,
      phone: fleet['phone'] as String?,
      email: fleet['email'] as String?,
      logoUrl: fleet['image'] as String?,
      onSave: (data) async {
        Navigator.of(context).pop(); // Close edit dialog
        
        try {
          // Update fleet via API
          final response = await _apiClient.dio.post(
            '/edit-fleet/${fleet['id']}',
            data: {
              'name': data['name'],
              'logo': data['image'],
            },
          );
          
          if (response.statusCode == 200) {
            // Update fleet data
            setState(() {
              _fleets[index] = {
                ..._fleets[index],
                'name': data['name'],
                'phone': data['phone'],
                'email': data['email'],
                'image': data['image'],
              };
            });

            // Show success dialog
            SuccessDialog.show(
              context,
              type: SuccessType.updated,
              entityName: 'Fleet',
              buttonText: 'View Fleets',
            );
          }
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update fleet: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }
}
