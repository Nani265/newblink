import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../../core/di/injection_container.dart';
import '../../../../../core/theme/app_colors.dart';
import '../bloc/installed_vehicles_cubit.dart';
import '../bloc/installed_vehicles_state.dart';
import 'installed_vehicles_table.dart';

class InstalledVehiclesTab extends StatelessWidget {
  const InstalledVehiclesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<InstalledVehiclesCubit>()..load(),
      child: const _InstalledVehiclesTabBody(),
    );
  }
}

class _InstalledVehiclesTabBody extends StatefulWidget {
  const _InstalledVehiclesTabBody();

  @override
  State<_InstalledVehiclesTabBody> createState() =>
      _InstalledVehiclesTabBodyState();
}

class _InstalledVehiclesTabBodyState extends State<_InstalledVehiclesTabBody> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      context.read<InstalledVehiclesCubit>().searchChanged(q);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<InstalledVehiclesCubit, InstalledVehiclesState>(
      builder: (context, state) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              _buildSearchField(),
              const SizedBox(height: 16),
              Expanded(child: _buildBody(context, state)),
              if (state.status == InstalledVehiclesStatus.loaded)
                _buildPagination(context, state),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchField() {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _searchController,
        style: GoogleFonts.inter(fontSize: 14, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: 'Search by plate, vehicle code, or device ID',
          hintStyle:
              GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
          prefixIcon: const Icon(
            LucideIcons.search,
            size: 16,
            color: AppColors.textSecondary,
          ),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        onChanged: _onSearchChanged,
      ),
    );
  }

  Widget _buildBody(BuildContext context, InstalledVehiclesState state) {
    switch (state.status) {
      case InstalledVehiclesStatus.initial:
      case InstalledVehiclesStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case InstalledVehiclesStatus.error:
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(LucideIcons.alertCircle,
                  size: 48, color: AppColors.error),
              const SizedBox(height: 16),
              Text(
                state.errorMessage ?? 'Something went wrong',
                style: GoogleFonts.inter(color: AppColors.error),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () =>
                    context.read<InstalledVehiclesCubit>().load(),
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                label: const Text('Retry'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        );
      case InstalledVehiclesStatus.loaded:
        if (state.search.isNotEmpty && state.items.isEmpty) {
          return Center(
            child: Text(
              "No results for '${state.search}'.",
              style: GoogleFonts.inter(
                  fontSize: 14, color: AppColors.textSecondary),
            ),
          );
        }
        return InstalledVehiclesTable(
          vehicles: state.items,
          startIndex: (state.page - 1) * state.limit,
        );
    }
  }

  Widget _buildPagination(
      BuildContext context, InstalledVehiclesState state) {
    final cubit = context.read<InstalledVehiclesCubit>();
    final atFirst = state.page <= 1;
    final atLast = state.page >= state.totalPages;

    final startItem =
        state.total > 0 ? (state.page - 1) * state.limit + 1 : 0;
    final endItem = (state.page * state.limit).clamp(0, state.total);

    final outlinedStyle = OutlinedButton.styleFrom(
      foregroundColor: AppColors.primary,
      disabledForegroundColor: AppColors.primary.withValues(alpha: 0.5),
      side: const BorderSide(color: AppColors.primary),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

    return Container(
      margin: const EdgeInsets.only(top: 16),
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
                      ? '$startItem–$endItem of ${state.total}'
                      : 'Showing $startItem to $endItem of ${state.total} vehicles',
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
                  opacity: atFirst ? 0.5 : 1.0,
                  child: OutlinedButton(
                    onPressed:
                        atFirst ? null : () => cubit.goToPage(state.page - 1),
                    style: outlinedStyle.copyWith(
                      padding:
                          WidgetStateProperty.all(const EdgeInsets.all(10)),
                    ),
                    child: const Icon(LucideIcons.chevronLeft, size: 18),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Page ${state.page} of ${state.totalPages}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 16),
                Opacity(
                  opacity: atLast ? 0.5 : 1.0,
                  child: OutlinedButton(
                    onPressed:
                        atLast ? null : () => cubit.goToPage(state.page + 1),
                    style: outlinedStyle.copyWith(
                      padding:
                          WidgetStateProperty.all(const EdgeInsets.all(10)),
                    ),
                    child: const Icon(LucideIcons.chevronRight, size: 18),
                  ),
                ),
              ] else ...[
                Opacity(
                  opacity: atFirst ? 0.5 : 1.0,
                  child: OutlinedButton(
                    onPressed:
                        atFirst ? null : () => cubit.goToPage(state.page - 1),
                    style: outlinedStyle,
                    child: Text(
                      'Previous',
                      style: GoogleFonts.inter(
                          fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Opacity(
                  opacity: atLast ? 0.5 : 1.0,
                  child: OutlinedButton(
                    onPressed:
                        atLast ? null : () => cubit.goToPage(state.page + 1),
                    style: outlinedStyle,
                    child: Text(
                      'Next',
                      style: GoogleFonts.inter(
                          fontSize: 14, fontWeight: FontWeight.w500),
                    ),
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
