import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/models/face_recognition_models.dart';
import '../widgets/face_recognition_alert_card.dart';

class FaceRecognitionAlertsPage extends StatefulWidget {
  const FaceRecognitionAlertsPage({super.key});

  @override
  State<FaceRecognitionAlertsPage> createState() => _FaceRecognitionAlertsPageState();
}

class _FaceRecognitionAlertsPageState extends State<FaceRecognitionAlertsPage> {
  List<FaceRecognitionAlertModel> _alerts = [];
  bool _isLoading = true;
  String? _error;
  int _currentPage = 1;
  int _totalPages = 1;
  String _filter = 'all'; // all, unread, unresolved

  @override
  void initState() {
    super.initState();
    _loadAlerts();
  }

  Future<void> _loadAlerts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final apiClient = sl<ApiClient>();
      final response = await apiClient.get(
        '/face-recognition/alerts',
        queryParameters: {'page': _currentPage, 'limit': 20},
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> data = response['data'] as List<dynamic>;
        final alerts = data.map((json) => FaceRecognitionAlertModel.fromJson(json)).toList();
        
        // Apply local filter
        List<FaceRecognitionAlertModel> filteredAlerts = alerts;
        if (_filter == 'unread') {
          filteredAlerts = alerts.where((a) => !a.isRead).toList();
        } else if (_filter == 'unresolved') {
          filteredAlerts = alerts.where((a) => !a.isResolved).toList();
        }

        final pagination = response['pagination'];
        setState(() {
          _alerts = filteredAlerts;
          _totalPages = pagination?['totalPages'] ?? 1;
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = response['message'] ?? 'Failed to load alerts';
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

  Future<void> _markAsRead(int alertId) async {
    try {
      final apiClient = sl<ApiClient>();
      await apiClient.put('/face-recognition/alerts/$alertId/read');
      _loadAlerts();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to mark as read: $e')),
      );
    }
  }

  Future<void> _resolveAlert(int alertId) async {
    try {
      final apiClient = sl<ApiClient>();
      await apiClient.put('/face-recognition/alerts/$alertId/resolve');
      _loadAlerts();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to resolve alert: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          _buildFilterBar(),
          Expanded(
            child: _buildContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.cardBackground,
        border: Border(
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              LucideIcons.scan,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Face Recognition Alerts',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Monitor driver recognition issues across your fleet',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _loadAlerts,
            icon: const Icon(LucideIcons.refreshCw),
            color: AppColors.textSecondary,
            tooltip: 'Refresh',
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          _buildFilterChip('All', 'all'),
          const SizedBox(width: 8),
          _buildFilterChip('Unread', 'unread'),
          const SizedBox(width: 8),
          _buildFilterChip('Unresolved', 'unresolved'),
          const Spacer(),
          Text(
            '${_alerts.length} alerts',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filter == value;
    return InkWell(
      onTap: () {
        setState(() {
          _filter = value;
        });
        _loadAlerts();
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.alertCircle,
              size: 48,
              color: AppColors.error.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Failed to load alerts',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadAlerts,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_alerts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(
                LucideIcons.checkCircle,
                size: 40,
                color: AppColors.success,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No alerts',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'All drivers are properly recognized',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAlerts,
      child: ListView.builder(
        padding: const EdgeInsets.all(24),
        itemCount: _alerts.length + (_totalPages > 1 ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _alerts.length) {
            return _buildPagination();
          }

          final alert = _alerts[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: FaceRecognitionAlertCard(
              alert: alert,
              onMarkAsRead: alert.isRead ? null : () => _markAsRead(alert.id),
              onResolve: alert.isResolved ? null : () => _resolveAlert(alert.id),
              onTap: () => _showAlertDetails(alert),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPagination() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: _currentPage > 1
                ? () {
                    setState(() => _currentPage--);
                    _loadAlerts();
                  }
                : null,
            icon: const Icon(LucideIcons.chevronLeft),
          ),
          const SizedBox(width: 16),
          Text(
            'Page $_currentPage of $_totalPages',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 16),
          IconButton(
            onPressed: _currentPage < _totalPages
                ? () {
                    setState(() => _currentPage++);
                    _loadAlerts();
                  }
                : null,
            icon: const Icon(LucideIcons.chevronRight),
          ),
        ],
      ),
    );
  }

  void _showAlertDetails(FaceRecognitionAlertModel alert) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              _getAlertIcon(alert.alertType),
              color: _getAlertColor(alert.alertType),
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                alert.alertTypeDisplay,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (alert.vehicle != null) ...[
                _buildDetailRow('Vehicle', '${alert.vehicle!.vehicleName} (${alert.vehicle!.plateNumber})'),
                const SizedBox(height: 12),
              ],
              _buildDetailRow('Message', alert.message),
              const SizedBox(height: 12),
              _buildDetailRow('Status', alert.isResolved ? 'Resolved' : (alert.isRead ? 'Read' : 'Unread')),
              const SizedBox(height: 12),
              _buildDetailRow('Created', _formatDateTime(alert.createdAt)),
              if (alert.imageUrl != null) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    alert.imageUrl!,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 200,
                      color: AppColors.background,
                      child: const Center(
                        child: Icon(LucideIcons.imageOff, color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (!alert.isRead)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _markAsRead(alert.id);
              },
              child: const Text('Mark as Read'),
            ),
          if (!alert.isResolved)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _resolveAlert(alert.id);
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.success),
              child: const Text('Resolve'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  IconData _getAlertIcon(String alertType) {
    switch (alertType) {
      case 'mismatch':
        return LucideIcons.userX;
      case 'no_match':
        return LucideIcons.helpCircle;
      case 'no_face':
        return LucideIcons.eyeOff;
      case 'unknown_face':
        return LucideIcons.userX;
      default:
        return LucideIcons.alertTriangle;
    }
  }

  Color _getAlertColor(String alertType) {
    switch (alertType) {
      case 'mismatch':
        return AppColors.error;
      case 'no_match':
        return AppColors.warning;
      case 'no_face':
        return AppColors.textSecondary;
      case 'unknown_face':
        return AppColors.warning;
      default:
        return AppColors.warning;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}
