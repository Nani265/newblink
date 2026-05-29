import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/success_dialog.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../data/models/driver_model.dart';
import '../bloc/drivers_cubit.dart';
import '../bloc/drivers_state.dart';
import '../widgets/delete_dialog.dart';
import '../widgets/driver_dialog.dart';
import '../widgets/driver_search_dropdown.dart';
import '../widgets/drivers_table.dart';
import '../widgets/transfer_driver_dialog.dart';

class DriversPage extends StatelessWidget {
  final Function(String)? onViewDriver;

  const DriversPage({super.key, this.onViewDriver});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => sl<DriversCubit>()..loadDrivers(),
      child: DriversView(onViewDriver: onViewDriver),
    );
  }
}

class DriversView extends StatelessWidget {
  final Function(String)? onViewDriver;

  const DriversView({super.key, this.onViewDriver});

  @override
  Widget build(BuildContext context) {
    return BlocListener<DriversCubit, DriversState>(
      listenWhen: (previous, current) {
        return previous.status != current.status &&
            (current.status == DriversStatus.createSuccess ||
             current.status == DriversStatus.updateSuccess ||
             current.status == DriversStatus.deleteSuccess ||
             current.status == DriversStatus.transferSuccess ||
             current.status == DriversStatus.error);
      },
      listener: (context, state) {
        if (state.status == DriversStatus.error) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage ?? 'An error occurred'),
              backgroundColor: AppColors.error,
            ),
          );
          return;
        }
        if (state.status == DriversStatus.createSuccess) {
          SuccessDialog.show(
            context,
            type: SuccessType.added,
            entityName: 'Driver',
            buttonText: 'View Drivers',
            onDismiss: () => context.read<DriversCubit>().resetStatus(),
          );
        } else if (state.status == DriversStatus.updateSuccess) {
          SuccessDialog.show(
            context,
            type: SuccessType.updated,
            entityName: 'Driver',
            buttonText: 'View Drivers',
            onDismiss: () => context.read<DriversCubit>().resetStatus(),
          );
        } else if (state.status == DriversStatus.deleteSuccess) {
          SuccessDialog.show(
            context,
            type: SuccessType.deleted,
            entityName: 'Driver',
            buttonText: 'View Drivers',
            onDismiss: () => context.read<DriversCubit>().resetStatus(),
          );
        } else if (state.status == DriversStatus.transferSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Driver transferred successfully'),
              backgroundColor: AppColors.success,
            ),
          );
          context.read<DriversCubit>().resetStatus();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              _buildToolbar(context),
              const SizedBox(height: 24),
              Expanded(
                child: BlocBuilder<DriversCubit, DriversState>(
                  builder: (context, state) {
                    if (state.status == DriversStatus.loading) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    if (state.status == DriversStatus.error) {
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
                          child: DriversTable(
                            drivers: state.paginatedDrivers,
                            startIndex: (state.currentPage - 1) * state.itemsPerPage,
                            driverStatuses: state.driverStatuses,
                            isAdmin: _isAdmin(context),
                            onViewDriver: (driver) {
                              onViewDriver?.call(driver.id.toString());
                            },
                            onEditDriver: (driver) {
                              _showEditDialog(context, driver);
                            },
                            onDeleteDriver: (driver) {
                              _showDeleteDialog(context, driver);
                            },
                            onTransferDriver: (driver) {
                              _showTransferDialog(context, driver);
                            },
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

  void _showAddDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => DriverDialog(
        mode: DriverDialogMode.add,
        onSave: (data) {
          context.read<DriversCubit>().createDriver(data);
        },
      ),
    );
  }

  void _showEditDialog(BuildContext context, DriverModel driver) {
    showDialog(
      context: context,
      builder: (dialogContext) => DriverDialog(
        mode: DriverDialogMode.edit,
        driver: driver,
        onSave: (data) {
          context.read<DriversCubit>().updateDriver(driver.id, data);
        },
      ),
    ).then((_) {
      // Refresh drivers list when dialog closes (in case face was registered)
      context.read<DriversCubit>().loadDrivers();
    });
  }

  void _showDeleteDialog(BuildContext context, DriverModel driver) {
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        onDelete: () {
          context.read<DriversCubit>().deleteDriver(driver.id);
        },
      ),
    );
  }

  void _showTransferDialog(BuildContext context, DriverModel driver) {
    showDialog(
      context: context,
      builder: (dialogContext) => TransferDriverDialog(
        driver: driver,
        onTransfer: (newOwnerId) {
          context.read<DriversCubit>().transferDriver(driver.id, newOwnerId);
        },
      ),
    );
  }

  bool _isAdmin(BuildContext context) {
    final authState = context.read<AuthCubit>().state;
    if (authState is AuthAuthenticated) {
      return authState.user.isAdmin;
    }
    return false;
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
    return DriverSearchDropdown(
      onDriverSelected: (driver) {
        onViewDriver?.call(driver.id.toString());
      },
    );
  }

  Widget _buildFilterDropdown(BuildContext context) {
    return BlocBuilder<DriversCubit, DriversState>(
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
                context.read<DriversCubit>().setFilter(value);
              },
            ),
          ),
        );
      },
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

  Widget _buildPagination(BuildContext context, DriversState state) {
    final startItem = state.totalDrivers > 0
        ? (state.currentPage - 1) * state.itemsPerPage + 1
        : 0;
    final endItem =
        (state.currentPage * state.itemsPerPage).clamp(0, state.totalDrivers);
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
                      ? '$startItem–$endItem of ${state.totalDrivers}'
                      : 'Showing $startItem to $endItem of ${state.totalDrivers} drivers',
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
                        ? () => context.read<DriversCubit>().previousPage()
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
                        ? () => context.read<DriversCubit>().nextPage()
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
                        ? () => context.read<DriversCubit>().previousPage()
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
                        ? () => context.read<DriversCubit>().nextPage()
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
