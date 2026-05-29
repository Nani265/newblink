import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/success_dialog.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../drivers/presentation/widgets/delete_dialog.dart';
import '../../data/models/vehicle_model.dart';
import '../bloc/vehicles_cubit.dart';
import '../bloc/vehicles_state.dart';
import '../widgets/assign_fleet_owner_dialog.dart';
import '../widgets/vehicle_dialog.dart';
import '../widgets/vehicle_search_dropdown.dart';
import '../widgets/vehicles_table.dart';

class VehiclesPage extends StatelessWidget {
  final Function(String)? onViewVehicle;
  final bool isAdmin;

  const VehiclesPage({super.key, this.onViewVehicle, this.isAdmin = false});

  @override
  Widget build(BuildContext context) {
    // Check if user is admin from AuthCubit if not explicitly passed
    bool adminStatus = isAdmin;
    final authState = context.read<AuthCubit>().state;
    if (authState is AuthAuthenticated) {
      adminStatus = authState.user.isAdmin;
    }
    
    return BlocProvider(
      create: (context) => sl<VehiclesCubit>()..loadVehicles(),
      child: VehiclesView(onViewVehicle: onViewVehicle, isAdmin: adminStatus),
    );
  }
}

class VehiclesView extends StatelessWidget {
  final Function(String)? onViewVehicle;
  final bool isAdmin;

  const VehiclesView({super.key, this.onViewVehicle, this.isAdmin = false});

  @override
  Widget build(BuildContext context) {
    return BlocListener<VehiclesCubit, VehiclesState>(
      listenWhen: (previous, current) {
        // Only listen when status changes TO a success status
        return previous.status != current.status &&
            (current.status == VehiclesStatus.createSuccess ||
             current.status == VehiclesStatus.updateSuccess ||
             current.status == VehiclesStatus.deleteSuccess ||
             current.status == VehiclesStatus.assignSuccess);
      },
      listener: (context, state) {
        if (state.status == VehiclesStatus.createSuccess) {
          SuccessDialog.show(
            context,
            type: SuccessType.added,
            entityName: 'vehicle',
            buttonText: 'View Vehicles',
            onDismiss: () => context.read<VehiclesCubit>().resetStatus(),
          );
        } else if (state.status == VehiclesStatus.updateSuccess) {
          SuccessDialog.show(
            context,
            type: SuccessType.updated,
            entityName: 'Vehicle',
            buttonText: 'View Vehicles',
            onDismiss: () => context.read<VehiclesCubit>().resetStatus(),
          );
        } else if (state.status == VehiclesStatus.deleteSuccess) {
          SuccessDialog.show(
            context,
            type: SuccessType.deleted,
            entityName: 'Vehicle',
            buttonText: 'View Vehicles',
            onDismiss: () => context.read<VehiclesCubit>().resetStatus(),
          );
        } else if (state.status == VehiclesStatus.assignSuccess) {
          SuccessDialog.show(
            context,
            type: SuccessType.updated,
            entityName: 'Vehicle assignment',
            buttonText: 'View Vehicles',
            onDismiss: () => context.read<VehiclesCubit>().resetStatus(),
          );
        }
      },
      child: Container(
        color: AppColors.background,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              _buildToolbar(context),
              const SizedBox(height: 24),
              Expanded(
                child: BlocBuilder<VehiclesCubit, VehiclesState>(
                  builder: (context, state) {
                    if (state.status == VehiclesStatus.loading) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    if (state.status == VehiclesStatus.error) {
                      return Center(
                        child: Text(
                          state.errorMessage ?? 'An error occurred',
                          style: GoogleFonts.inter(color: AppColors.error),
                        ),
                      );
                    }

                    return Column(
                      children: [
                        Expanded(
                          child: VehiclesTable(
                            vehicles: state.paginatedVehicles,
                            startIndex: (state.currentPage - 1) * state.itemsPerPage,
                            vehicleStatuses: state.vehicleStatuses,
                            isAdmin: isAdmin,
                            onViewVehicle: (vehicle) {
                              onViewVehicle?.call(vehicle.id.toString());
                            },
                            onEditVehicle: (vehicle) {
                              _showEditDialog(context, vehicle);
                            },
                            onDeleteVehicle: (vehicle) {
                              _showDeleteDialog(context, vehicle);
                            },
                            onAssignFleetOwner: isAdmin ? (vehicle) {
                              _showAssignFleetOwnerDialog(context, vehicle);
                            } : null,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildPagination(context, state),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _buildSearchField(context)),
        const SizedBox(width: 12),
        _buildFilterDropdown(context),
        const SizedBox(width: 12),
        _buildAddButton(context),
      ],
    );
  }

  Widget _buildSearchField(BuildContext context) {
    return VehicleSearchDropdown(
      onVehicleSelected: (vehicle) {
        onViewVehicle?.call(vehicle.id.toString());
      },
    );
  }

  Widget _buildFilterDropdown(BuildContext context) {
    return BlocBuilder<VehiclesCubit, VehiclesState>(
      builder: (context, state) {
        return Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: state.filterBy,
              hint: Text(
                'Filter by',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down,
                color: AppColors.textSecondary,
              ),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text(
                    'All',
                    style: GoogleFonts.inter(fontSize: 14),
                  ),
                ),
                DropdownMenuItem(
                  value: 'Running',
                  child: Text(
                    'Running',
                    style: GoogleFonts.inter(fontSize: 14),
                  ),
                ),
                DropdownMenuItem(
                  value: 'Idle',
                  child: Text(
                    'Idle',
                    style: GoogleFonts.inter(fontSize: 14),
                  ),
                ),
              ],
              onChanged: (value) {
                context.read<VehiclesCubit>().setFilter(value);
              },
            ),
          ),
        );
      },
    );
  }

  void _showAddDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => VehicleDialog(
        mode: VehicleDialogMode.add,
        isAdmin: isAdmin,
        onSave: (data) {
          context.read<VehiclesCubit>().createVehicle(data);
        },
      ),
    );
  }

  void _showEditDialog(BuildContext context, VehicleModel vehicle) {
    showDialog(
      context: context,
      builder: (dialogContext) => VehicleDialog(
        mode: VehicleDialogMode.edit,
        vehicle: vehicle,
        isAdmin: isAdmin,
        onSave: (data) {
          context.read<VehiclesCubit>().updateVehicle(vehicle.id, data);
        },
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, VehicleModel vehicle) {
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        onDelete: () {
          context.read<VehiclesCubit>().deleteVehicle(vehicle.id);
        },
      ),
    );
  }

  void _showAssignFleetOwnerDialog(BuildContext context, VehicleModel vehicle) {
    showDialog(
      context: context,
      builder: (dialogContext) => AssignFleetOwnerDialog(
        vehicle: vehicle,
        onAssign: (ownerId) {
          context.read<VehiclesCubit>().assignVehicleToFleetOwner(vehicle.id, ownerId);
        },
      ),
    );
  }

  Widget _buildAddButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => _showAddDialog(context),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      icon: const Icon(LucideIcons.plus, size: 18),
      label: Text(
        'Add',
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildPagination(BuildContext context, VehiclesState state) {
    final startItem = state.totalVehicles > 0
        ? (state.currentPage - 1) * state.itemsPerPage + 1
        : 0;
    final endItem =
        (state.currentPage * state.itemsPerPage).clamp(0, state.totalVehicles);
    final canPrev = state.currentPage > 1;
    final canNext = state.currentPage < state.totalPages;

    final outlinedStyle = OutlinedButton.styleFrom(
      foregroundColor: AppColors.primary,
      disabledForegroundColor: AppColors.primary.withValues(alpha: 0.5),
      side: const BorderSide(color: AppColors.primary),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 500;
          return Row(
            children: [
              Flexible(
                child: Text(
                  isNarrow
                      ? '$startItem–$endItem of ${state.totalVehicles}'
                      : 'Showing $startItem to $endItem of ${state.totalVehicles} vehicles',
                  style: GoogleFonts.inter(
                    fontSize: isNarrow ? 12 : 14,
                    color: AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 16),
              if (isNarrow) ...[
                Opacity(
                  opacity: canPrev ? 1.0 : 0.5,
                  child: OutlinedButton(
                    onPressed: canPrev
                        ? () => context.read<VehiclesCubit>().previousPage()
                        : null,
                    style: outlinedStyle.copyWith(
                      padding: WidgetStateProperty.all(const EdgeInsets.all(10)),
                    ),
                    child: const Icon(LucideIcons.chevronLeft, size: 18),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Page ${state.currentPage} of ${state.totalPages}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 16),
                Opacity(
                  opacity: canNext ? 1.0 : 0.5,
                  child: OutlinedButton(
                    onPressed: canNext
                        ? () => context.read<VehiclesCubit>().nextPage()
                        : null,
                    style: outlinedStyle.copyWith(
                      padding: WidgetStateProperty.all(const EdgeInsets.all(10)),
                    ),
                    child: const Icon(LucideIcons.chevronRight, size: 18),
                  ),
                ),
              ] else ...[
                Opacity(
                  opacity: canPrev ? 1.0 : 0.5,
                  child: OutlinedButton(
                    onPressed: canPrev
                        ? () => context.read<VehiclesCubit>().previousPage()
                        : null,
                    style: outlinedStyle,
                    child: Text('Previous',
                        style: GoogleFonts.inter(
                            fontSize: 14, fontWeight: FontWeight.w500)),
                  ),
                ),
                const SizedBox(width: 16),
                Opacity(
                  opacity: canNext ? 1.0 : 0.5,
                  child: OutlinedButton(
                    onPressed: canNext
                        ? () => context.read<VehiclesCubit>().nextPage()
                        : null,
                    style: outlinedStyle,
                    child: Text('Next',
                        style: GoogleFonts.inter(
                            fontSize: 14, fontWeight: FontWeight.w500)),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
