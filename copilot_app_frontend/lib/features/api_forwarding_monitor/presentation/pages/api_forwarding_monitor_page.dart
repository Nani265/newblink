import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/api_forwarding_monitor_cubit.dart';
import '../bloc/api_forwarding_monitor_state.dart';
import '../widgets/metric_stat_card.dart';
import '../widgets/success_rate_card.dart';
import '../widgets/error_breakdown_card.dart';
import '../widgets/gps_image_matching_card.dart';
import '../widgets/active_forwarders_card.dart';

class ApiForwardingMonitorPage extends StatelessWidget {
  const ApiForwardingMonitorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = sl<ApiForwardingMonitorCubit>();
        cubit.loadData();
        cubit.startAutoRefresh();
        return cubit;
      },
      child: const _ApiForwardingMonitorView(),
    );
  }
}

class _ApiForwardingMonitorView extends StatelessWidget {
  const _ApiForwardingMonitorView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ApiForwardingMonitorCubit, ApiForwardingMonitorState>(
      builder: (context, state) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, state),
              const SizedBox(height: 24),
              if (state.status == ApiForwardingMonitorStatus.loading &&
                  state.metrics == null)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(64),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (state.status == ApiForwardingMonitorStatus.error &&
                  state.metrics == null)
                _buildErrorView(context, state)
              else if (state.metrics != null)
                _buildDashboard(context, state),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(
      BuildContext context, ApiForwardingMonitorState state) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child:
              Icon(LucideIcons.activity, color: AppColors.primary, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'API Forwarding Monitor',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    'Real-time monitoring of data forwarding to external APIs',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (state.lastUpdated != null) ...[
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Updated ${DateFormat('HH:mm:ss').format(state.lastUpdated!)}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () =>
              context.read<ApiForwardingMonitorCubit>().loadData(),
          icon: const Icon(LucideIcons.refreshCw),
          tooltip: 'Refresh',
        ),
      ],
    );
  }

  Widget _buildErrorView(
      BuildContext context, ApiForwardingMonitorState state) {
    return Center(
      child: Column(
        children: [
          Icon(LucideIcons.alertCircle, size: 48, color: AppColors.error),
          const SizedBox(height: 16),
          Text(
            state.errorMessage ?? 'Failed to load metrics',
            style: GoogleFonts.inter(color: AppColors.error),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () =>
                context.read<ApiForwardingMonitorCubit>().loadData(),
            icon: const Icon(LucideIcons.refreshCw, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard(
      BuildContext context, ApiForwardingMonitorState state) {
    final metrics = state.metrics!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Overview stat cards
        LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth > 1200
                ? 6
                : constraints.maxWidth > 800
                    ? 3
                    : 2;
            return GridView.count(
              crossAxisCount: crossAxisCount,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.6,
              children: [
                MetricStatCard(
                  title: 'Total Requests',
                  value: metrics.forwardingRequests.toString(),
                  icon: LucideIcons.send,
                  iconColor: AppColors.primary,
                ),
                MetricStatCard(
                  title: 'Successful',
                  value: metrics.forwardingSuccess.toString(),
                  icon: LucideIcons.checkCircle,
                  iconColor: AppColors.success,
                  valueColor: AppColors.success,
                ),
                MetricStatCard(
                  title: 'Failed',
                  value: metrics.forwardingFailed.toString(),
                  icon: LucideIcons.xCircle,
                  iconColor: AppColors.error,
                  valueColor:
                      metrics.forwardingFailed > 0 ? AppColors.error : null,
                ),
                MetricStatCard(
                  title: 'Avg Latency',
                  value:
                      '${metrics.forwardingLatencyAvgMs.toStringAsFixed(0)}ms',
                  icon: LucideIcons.timer,
                  iconColor: AppColors.warning,
                  subtitle: 'max ${metrics.forwardingLatencyMaxMs.toStringAsFixed(0)}ms',
                  valueColor: metrics.forwardingLatencyAvgMs > 2000
                      ? AppColors.error
                      : metrics.forwardingLatencyAvgMs > 500
                          ? AppColors.warning
                          : null,
                ),
                MetricStatCard(
                  title: 'Active Users',
                  value: metrics.forwardingActiveUsers.toString(),
                  icon: LucideIcons.users,
                  iconColor: AppColors.info,
                ),
                MetricStatCard(
                  title: 'Data Sent',
                  value: metrics.bytesSentFormatted,
                  icon: LucideIcons.upload,
                  iconColor: const Color(0xFF7C3AED),
                  subtitle: 'buffer: ${metrics.forwardingBufferSize}',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),

        // Second row: Success Rate + Error Breakdown + GPS Matching
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 280,
                    child: SuccessRateCard(metrics: metrics),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ErrorBreakdownCard(metrics: metrics),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: GpsImageMatchingCard(metrics: metrics),
                  ),
                ],
              );
            }
            return Column(
              children: [
                SuccessRateCard(metrics: metrics),
                const SizedBox(height: 16),
                ErrorBreakdownCard(metrics: metrics),
                const SizedBox(height: 16),
                GpsImageMatchingCard(metrics: metrics),
              ],
            );
          },
        ),
        const SizedBox(height: 24),

        // Fleet owners table
        ActiveForwardersCard(fleetOwners: state.fleetOwners),
      ],
    );
  }
}
