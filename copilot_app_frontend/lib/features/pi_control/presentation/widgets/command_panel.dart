import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:crypto/crypto.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/datasources/pi_control_remote_datasource.dart';
import '../../domain/entities/pi_device.dart';

class CommandPanel extends StatefulWidget {
  final PiDevice device;
  final bool sendingCommand;
  final String? commandMessage;
  final bool commandSuccess;
  final CommandResponseModel? commandResponse;
  final List<CommandHistoryEntry> commandHistory;
  final SystemMetricsModel? systemMetrics;
  final Function(PiCommand, {Map<String, dynamic>? params}) onSendCommand;
  final VoidCallback onClose;

  const CommandPanel({
    super.key,
    required this.device,
    required this.sendingCommand,
    this.commandMessage,
    required this.commandSuccess,
    this.commandResponse,
    this.commandHistory = const [],
    this.systemMetrics,
    required this.onSendCommand,
    required this.onClose,
  });

  @override
  State<CommandPanel> createState() => _CommandPanelState();
}

class _CommandPanelState extends State<CommandPanel> with SingleTickerProviderStateMixin {
  bool _isRebooting = false;
  int _rebootCountdown = 90;
  Timer? _rebootTimer;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _rebootTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CommandPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Check if device came back online after reboot
    if (_isRebooting && widget.device.isOnline && !oldWidget.device.isOnline) {
      _stopRebootAnimation();
    }
  }

  void _startRebootAnimation() {
    setState(() {
      _isRebooting = true;
      _rebootCountdown = 90;
    });
    _pulseController.repeat(reverse: true);
    
    _rebootTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_rebootCountdown > 0) {
        setState(() => _rebootCountdown--);
      } else {
        _stopRebootAnimation();
      }
    });
  }

  void _stopRebootAnimation() {
    _rebootTimer?.cancel();
    _pulseController.stop();
    setState(() => _isRebooting = false);
  }

  @override
  Widget build(BuildContext context) {
    // Show reboot overlay if rebooting
    if (_isRebooting) {
      return _buildRebootOverlay();
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Compact header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.device.isOnline ? AppColors.success : Colors.grey,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.device.deviceId,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  onPressed: widget.onClose,
                  icon: Icon(LucideIcons.x, size: 18),
                  color: AppColors.textSecondary,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              ],
            ),
          ),
          // System metrics row (compact)
          if (widget.systemMetrics != null)
            _CompactMetrics(metrics: widget.systemMetrics!),
          // Content - Scrollable
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Quick actions grid
                  _QuickActionsGrid(
                    sendingCommand: widget.sendingCommand,
                    onCommand: (cmd, {Map<String, dynamic>? params}) => _handleCommand(context, cmd, params: params),
                    dmsServices: widget.device.dmsServices,
                  ),
                  // Command result
                  if (widget.commandMessage != null) ...[
                    const SizedBox(height: 12),
                    _ResultBanner(
                      message: widget.commandMessage!,
                      isSuccess: widget.commandSuccess,
                    ),
                  ],
                  // Command response
                  if (widget.commandResponse != null) ...[
                    const SizedBox(height: 12),
                    _CommandResponseCard(response: widget.commandResponse!),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(PiCommandCategory category) {
    switch (category) {
      case PiCommandCategory.device:
        return AppColors.primary;
      case PiCommandCategory.services:
        return Colors.teal;
      case PiCommandCategory.gpsService:
        return AppColors.success;
      case PiCommandCategory.alerts:
        return AppColors.warning;
      case PiCommandCategory.files:
        return Colors.indigo;
      case PiCommandCategory.shell:
        return Colors.deepOrange;
      case PiCommandCategory.ota:
        return Colors.cyan;
      case PiCommandCategory.config:
        return Colors.blueGrey;
      case PiCommandCategory.logs:
        return Colors.purple;
    }
  }

  void _handleCommand(BuildContext context, PiCommand command, {Map<String, dynamic>? params}) {
    if (command.isDangerous) {
      // Show confirmation dialog for dangerous commands
      final (title, message, buttonText) = _getConfirmationText(command);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            title,
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          content: Text(
            message,
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.onSendCommand(command, params: params);
                // Start reboot animation if reboot command
                if (command == PiCommand.reboot) {
                  _startRebootAnimation();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
              child: Text(buttonText, style: GoogleFonts.inter(color: Colors.white)),
            ),
          ],
        ),
      );
    } else if (command == PiCommand.getLogs) {
      // Show service selector for logs
      _showLogsDialog(context);
    } else {
      widget.onSendCommand(command, params: params);
    }
  }

  Widget _buildRebootOverlay() {
    final minutes = _rebootCountdown ~/ 60;
    final seconds = _rebootCountdown % 60;
    final timeStr = '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.device.deviceId,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Restarting',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Animation content
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animated icon
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulseAnimation.value,
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(
                              LucideIcons.refreshCw,
                              size: 48,
                              color: AppColors.warning,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Device is Restarting',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Please wait while the device restarts...',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Countdown timer
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.clock, size: 20, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Text(
                          timeStr,
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Progress indicator
                  SizedBox(
                    width: 200,
                    child: LinearProgressIndicator(
                      value: 1 - (_rebootCountdown / 90),
                      backgroundColor: Colors.grey.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.warning),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Cancel button
                  TextButton.icon(
                    onPressed: _stopRebootAnimation,
                    icon: Icon(LucideIcons.x, size: 16, color: AppColors.textSecondary),
                    label: Text(
                      'Dismiss',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLogsDialog(BuildContext context) {
    String selectedService = 'facial';
    int lineCount = 50;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Row(
            children: [
              Icon(LucideIcons.fileText, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Text('View Logs', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Service', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: selectedService,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                items: const [
                  DropdownMenuItem(value: 'facial', child: Text('Facial Detection')),
                  DropdownMenuItem(value: 'get_gps_data', child: Text('GPS Data')),
                  DropdownMenuItem(value: 'upload_images', child: Text('Image Uploader')),
                  DropdownMenuItem(value: 'pi-control', child: Text('Pi Control')),
                ],
                onChanged: (v) => setState(() => selectedService = v!),
              ),
              const SizedBox(height: 16),
              Text('Lines', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: lineCount,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                items: const [
                  DropdownMenuItem(value: 25, child: Text('25 lines')),
                  DropdownMenuItem(value: 50, child: Text('50 lines')),
                  DropdownMenuItem(value: 100, child: Text('100 lines')),
                  DropdownMenuItem(value: 200, child: Text('200 lines')),
                ],
                onChanged: (v) => setState(() => lineCount = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.onSendCommand(PiCommand.getLogs, params: {
                  'service': selectedService,
                  'lines': lineCount,
                });
              },
              icon: Icon(LucideIcons.download, size: 16),
              label: Text('Fetch Logs', style: GoogleFonts.inter()),
            ),
          ],
        ),
      ),
    );
  }
  
  (String, String, String) _getConfirmationText(PiCommand command) {
    switch (command) {
      case PiCommand.reboot:
        return (
          'Confirm Reboot',
          'Are you sure you want to reboot device ${widget.device.deviceId}?\n\nThe device will be offline for 1-2 minutes during restart.',
          'Reboot',
        );
      case PiCommand.stopGps:
        return (
          'Stop GPS Tracker',
          'Are you sure you want to stop the GPS tracking service on ${widget.device.deviceId}?\n\nThe device will stop sending location data.',
          'Stop GPS',
        );
      case PiCommand.disableGps:
        return (
          'Disable GPS on Boot',
          'Are you sure you want to disable GPS tracking on boot for ${widget.device.deviceId}?\n\nGPS will not start automatically after reboot.',
          'Disable',
        );
      default:
        return ('Confirm', 'Are you sure?', 'Confirm');
    }
  }
}

class _CommandButton extends StatelessWidget {
  final PiCommand command;
  final bool isLoading;
  final bool isDangerous;
  final VoidCallback onPressed;

  const _CommandButton({
    required this.command,
    required this.isLoading,
    required this.isDangerous,
    required this.onPressed,
  });

  IconData get _icon {
    switch (command) {
      // Device commands
      case PiCommand.ping:
        return LucideIcons.radio;
      case PiCommand.status:
        return LucideIcons.activity;
      case PiCommand.reboot:
        return LucideIcons.power;
      case PiCommand.shutdown:
        return LucideIcons.powerOff;
      case PiCommand.getConfig:
        return LucideIcons.settings;
      case PiCommand.getStats:
        return LucideIcons.barChart2;
      case PiCommand.systemInfo:
        return LucideIcons.cpu;
      case PiCommand.networkInfo:
        return LucideIcons.wifi;
      case PiCommand.diskInfo:
        return LucideIcons.hardDrive;
      case PiCommand.processList:
        return LucideIcons.list;
      // Service commands
      case PiCommand.listServices:
        return LucideIcons.layers;
      case PiCommand.serviceStatus:
        return LucideIcons.activity;
      case PiCommand.startService:
        return LucideIcons.play;
      case PiCommand.stopService:
        return LucideIcons.square;
      case PiCommand.restartService:
        return LucideIcons.refreshCw;
      case PiCommand.enableService:
        return LucideIcons.toggleRight;
      case PiCommand.disableService:
        return LucideIcons.toggleLeft;
      // DMS batch commands
      case PiCommand.dmsStatus:
        return LucideIcons.activity;
      case PiCommand.startAllDms:
        return LucideIcons.playCircle;
      case PiCommand.stopAllDms:
        return LucideIcons.stopCircle;
      case PiCommand.restartAllDms:
        return LucideIcons.refreshCw;
      // Individual DMS service commands
      case PiCommand.startFacial:
      case PiCommand.startGpsData:
      case PiCommand.startUploader:
        return LucideIcons.play;
      case PiCommand.stopFacial:
      case PiCommand.stopGpsData:
      case PiCommand.stopUploader:
        return LucideIcons.square;
      case PiCommand.restartFacial:
      case PiCommand.restartGpsData:
      case PiCommand.restartUploader:
        return LucideIcons.refreshCw;
      // GPS commands
      case PiCommand.startGps:
        return LucideIcons.play;
      case PiCommand.stopGps:
        return LucideIcons.square;
      case PiCommand.restartGps:
        return LucideIcons.refreshCw;
      case PiCommand.enableGps:
        return LucideIcons.toggleRight;
      case PiCommand.disableGps:
        return LucideIcons.toggleLeft;
      // Alert commands
      case PiCommand.getAlerts:
        return LucideIcons.bell;
      case PiCommand.getAlertHistory:
        return LucideIcons.history;
      case PiCommand.acknowledgeAlert:
        return LucideIcons.checkCircle;
      case PiCommand.clearAlerts:
        return LucideIcons.bellOff;
      case PiCommand.getThresholds:
        return LucideIcons.sliders;
      case PiCommand.setThresholds:
        return LucideIcons.slidersHorizontal;
      // File commands
      case PiCommand.listFiles:
        return LucideIcons.folderOpen;
      case PiCommand.readFile:
        return LucideIcons.fileText;
      case PiCommand.writeFile:
        return LucideIcons.filePlus;
      case PiCommand.deleteFile:
        return LucideIcons.trash2;
      case PiCommand.uploadFile:
        return LucideIcons.upload;
      case PiCommand.downloadFile:
        return LucideIcons.download;
      // Shell commands
      case PiCommand.shellExec:
        return LucideIcons.terminal;
      case PiCommand.shellScript:
        return LucideIcons.code;
      // OTA commands
      case PiCommand.otaStatus:
        return LucideIcons.info;
      case PiCommand.otaCheck:
        return LucideIcons.search;
      case PiCommand.otaDownload:
        return LucideIcons.download;
      case PiCommand.otaPrepare:
        return LucideIcons.packageCheck;
      case PiCommand.otaApply:
        return LucideIcons.rocket;
      case PiCommand.otaRollback:
        return LucideIcons.undo;
      case PiCommand.otaListBackups:
        return LucideIcons.archive;
      case PiCommand.otaCleanup:
        return LucideIcons.trash;
      // Config commands
      case PiCommand.configGet:
        return LucideIcons.settings;
      case PiCommand.configSet:
        return LucideIcons.edit;
      case PiCommand.configDelete:
        return LucideIcons.x;
      case PiCommand.configReset:
        return LucideIcons.rotateCcw;
      // Logs
      case PiCommand.getLogs:
        return LucideIcons.fileText;
    }
  }

  Color get _buttonColor {
    if (isDangerous) return AppColors.error;
    switch (command.category) {
      case PiCommandCategory.device:
        return AppColors.primary;
      case PiCommandCategory.services:
        return Colors.teal;
      case PiCommandCategory.gpsService:
        return AppColors.success;
      case PiCommandCategory.alerts:
        return AppColors.warning;
      case PiCommandCategory.files:
        return Colors.indigo;
      case PiCommandCategory.shell:
        return Colors.deepOrange;
      case PiCommandCategory.ota:
        return Colors.cyan;
      case PiCommandCategory.config:
        return Colors.blueGrey;
      case PiCommandCategory.logs:
        return Colors.purple;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLoading ? null : onPressed,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _buttonColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _buttonColor.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLoading)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _buttonColor,
                  ),
                )
              else
                Icon(_icon, size: 14, color: _buttonColor),
              const SizedBox(width: 8),
              Text(
                command.label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _buttonColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact metrics display
class _CompactMetrics extends StatelessWidget {
  final SystemMetricsModel metrics;

  const _CompactMetrics({required this.metrics});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          _MetricItem(
            icon: LucideIcons.cpu,
            value: '${metrics.cpuPercent.toStringAsFixed(0)}%',
            label: 'CPU',
            color: _getColor(metrics.cpuPercent),
          ),
          const SizedBox(width: 16),
          _MetricItem(
            icon: LucideIcons.thermometer,
            value: '${metrics.cpuTemp.toStringAsFixed(0)}°C',
            label: 'Temp',
            color: _getColor(metrics.cpuTemp, isTemp: true),
          ),
          const SizedBox(width: 16),
          _MetricItem(
            icon: LucideIcons.memoryStick,
            value: '${metrics.memPercent.toStringAsFixed(0)}%',
            label: 'RAM',
            color: _getColor(metrics.memPercent),
          ),
          const SizedBox(width: 16),
          _MetricItem(
            icon: LucideIcons.hardDrive,
            value: '${metrics.diskPercent.toStringAsFixed(0)}%',
            label: 'Disk',
            color: _getColor(metrics.diskPercent),
          ),
        ],
      ),
    );
  }

  Color _getColor(double value, {bool isTemp = false}) {
    if (isTemp) {
      if (value >= 80) return AppColors.error;
      if (value >= 70) return AppColors.warning;
      return AppColors.success;
    }
    if (value >= 90) return AppColors.error;
    if (value >= 70) return AppColors.warning;
    return AppColors.primary;
  }
}

class _MetricItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _MetricItem({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// Quick actions grid - simplified command buttons
class _QuickActionsGrid extends StatelessWidget {
  final bool sendingCommand;
  final Function(PiCommand, {Map<String, dynamic>? params}) onCommand;
  final DmsServicesStatus? dmsServices;

  const _QuickActionsGrid({
    required this.sendingCommand,
    required this.onCommand,
    this.dmsServices,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Device commands
        Text(
          'Device',
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _ActionChip(
              label: 'Check Connection',
              icon: LucideIcons.radio,
              onTap: () => onCommand(PiCommand.ping),
              isLoading: sendingCommand,
            ),
            _ActionChip(
              label: 'Restart Device',
              icon: LucideIcons.refreshCw,
              onTap: () => onCommand(PiCommand.reboot),
              isLoading: sendingCommand,
              isDanger: true,
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Services (DMS - Facial, GPS, Uploader)
        _DmsServicesSection(
          dmsServices: dmsServices,
          sendingCommand: sendingCommand,
          onCommand: onCommand,
        ),
        const SizedBox(height: 14),
        // Diagnostics - only View Logs
        Text(
          'Diagnostics',
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _ActionChip(
              label: 'View Logs',
              icon: LucideIcons.fileText,
              onTap: () => onCommand(PiCommand.getLogs),
              isLoading: sendingCommand,
              color: Colors.purple,
            ),
          ],
        ),
      ],
    );
  }
}

/// Show file upload dialog
void _showFileUploadDialog(
  BuildContext context,
  Function(PiCommand, {Map<String, dynamic>? params}) onCommand,
  bool isLoading,
) {
  showDialog(
    context: context,
    builder: (dialogContext) => _FileUploadDialog(
      onUpload: (filename, content, targetDir, isCompressed) {
        onCommand(PiCommand.uploadFile, params: {
          'filename': filename,
          'content': content,
          'target_dir': targetDir,
          'is_compressed': isCompressed,
        });
        Navigator.pop(dialogContext);
      },
    ),
  );
}

/// Show file download dialog
void _showFileDownloadDialog(
  BuildContext context,
  Function(PiCommand, {Map<String, dynamic>? params}) onCommand,
) {
  showDialog(
    context: context,
    builder: (dialogContext) => _FileDownloadDialog(
      onDownload: (filePath) {
        onCommand(PiCommand.downloadFile, params: {
          'path': filePath,
        });
        Navigator.pop(dialogContext);
      },
    ),
  );
}

/// File upload dialog widget
class _FileUploadDialog extends StatefulWidget {
  final Function(String filename, String content, String targetDir, bool isCompressed) onUpload;

  const _FileUploadDialog({required this.onUpload});

  @override
  State<_FileUploadDialog> createState() => _FileUploadDialogState();
}

class _FileUploadDialogState extends State<_FileUploadDialog> {
  final _targetDirController = TextEditingController(text: '/home/pi/uploads');
  String? _selectedFileName;
  int? _selectedFileSize;
  int? _compressedSize;
  String? _fileContent;
  bool _isLoading = false;
  bool _isCompressed = false;

  @override
  void dispose() {
    _targetDirController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() => _isLoading = true);
    try {
      final result = await FilePicker.platform.pickFiles(withData: true);
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.bytes != null) {
          final originalBytes = file.bytes!;
          final originalSize = originalBytes.length;
          
          // Compress with gzip
          final compressedBytes = gzip.encode(originalBytes);
          final compressedSize = compressedBytes.length;
          
          // Only use compression if it actually reduces size
          final useCompression = compressedSize < originalSize;
          final bytesToSend = useCompression ? compressedBytes : originalBytes;
          
          setState(() {
            _selectedFileName = file.name;
            _selectedFileSize = originalSize;
            _compressedSize = useCompression ? compressedSize : null;
            _fileContent = base64Encode(bytesToSend);
            _isCompressed = useCompression;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking file: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  
  int _getCompressionPercent() {
    if (_selectedFileSize == null || _compressedSize == null) return 0;
    return ((1 - _compressedSize! / _selectedFileSize!) * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Row(
        children: [
          Icon(LucideIcons.upload, color: Colors.indigo, size: 20),
          const SizedBox(width: 8),
          Text(
            'Upload File',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // File picker
            InkWell(
              onTap: _isLoading ? null : _pickFile,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _selectedFileName != null
                      ? AppColors.success.withValues(alpha: 0.1)
                      : Colors.grey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _selectedFileName != null
                        ? AppColors.success.withValues(alpha: 0.3)
                        : Colors.grey.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  children: [
                    if (_isLoading)
                      const CircularProgressIndicator(strokeWidth: 2)
                    else if (_selectedFileName != null) ...[
                      Icon(LucideIcons.fileCheck, size: 28, color: AppColors.success),
                      const SizedBox(height: 8),
                      Text(
                        _selectedFileName!,
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        _formatFileSize(_selectedFileSize!),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_isCompressed && _compressedSize != null) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Compressed: ${_formatFileSize(_compressedSize!)} (-${_getCompressionPercent()}%)',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ] else ...[
                      Icon(LucideIcons.uploadCloud, size: 28, color: Colors.grey),
                      const SizedBox(height: 8),
                      Text(
                        'Click to select file',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Target directory
            TextField(
              controller: _targetDirController,
              style: GoogleFonts.jetBrainsMono(fontSize: 12, color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Target Directory',
                labelStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
        ),
        ElevatedButton(
          onPressed: _selectedFileName != null && _fileContent != null
              ? () => widget.onUpload(
                    _selectedFileName!,
                    _fileContent!,
                    _targetDirController.text,
                    _isCompressed,
                  )
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
          ),
          child: Text('Upload', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

/// File download dialog widget
class _FileDownloadDialog extends StatefulWidget {
  final Function(String filePath) onDownload;

  const _FileDownloadDialog({required this.onDownload});

  @override
  State<_FileDownloadDialog> createState() => _FileDownloadDialogState();
}

class _FileDownloadDialogState extends State<_FileDownloadDialog> {
  final _filePathController = TextEditingController();
  bool _isValid = false;

  @override
  void initState() {
    super.initState();
    _filePathController.addListener(_validateInput);
  }

  void _validateInput() {
    final isValid = _filePathController.text.trim().isNotEmpty;
    if (isValid != _isValid) {
      setState(() => _isValid = isValid);
    }
  }

  @override
  void dispose() {
    _filePathController.removeListener(_validateInput);
    _filePathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Row(
        children: [
          Icon(LucideIcons.download, color: Colors.indigo, size: 20),
          const SizedBox(width: 8),
          Text(
            'Download File',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _filePathController,
              style: GoogleFonts.jetBrainsMono(fontSize: 12, color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'File Path',
                hintText: '/home/pi/uploads/example.txt',
                labelStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                hintStyle: GoogleFonts.jetBrainsMono(
                  fontSize: 11,
                  color: AppColors.textSecondary.withValues(alpha: 0.5),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.info, size: 14, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Enter the full path to the file on the device.',
                      style: GoogleFonts.inter(fontSize: 10, color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
        ),
        ElevatedButton(
          onPressed: _isValid
              ? () => widget.onDownload(_filePathController.text.trim())
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
          ),
          child: Text('Download', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

/// DMS Services section with live status indicators
class _DmsServicesSection extends StatelessWidget {
  final DmsServicesStatus? dmsServices;
  final bool sendingCommand;
  final Function(PiCommand) onCommand;

  const _DmsServicesSection({
    required this.dmsServices,
    required this.sendingCommand,
    required this.onCommand,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Services (DMS)',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            if (dmsServices != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: dmsServices!.allRunning
                      ? AppColors.success.withValues(alpha: 0.1)
                      : dmsServices!.anyRunning
                          ? AppColors.warning.withValues(alpha: 0.1)
                          : Colors.grey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${dmsServices!.runningCount}/${dmsServices!.totalCount} running',
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: dmsServices!.allRunning
                        ? AppColors.success
                        : dmsServices!.anyRunning
                            ? AppColors.warning
                            : Colors.grey,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        // Service status cards with individual controls
        if (dmsServices != null) ...[
          _DmsServiceCard(
            name: 'Facial',
            service: dmsServices!.facial,
            onStart: () => onCommand(PiCommand.startFacial),
            onStop: () => onCommand(PiCommand.stopFacial),
            onRestart: () => onCommand(PiCommand.restartFacial),
            isLoading: sendingCommand,
          ),
          const SizedBox(height: 6),
          _DmsServiceCard(
            name: 'GPS Data',
            service: dmsServices!.getGpsData,
            onStart: () => onCommand(PiCommand.startGpsData),
            onStop: () => onCommand(PiCommand.stopGpsData),
            onRestart: () => onCommand(PiCommand.restartGpsData),
            isLoading: sendingCommand,
          ),
          const SizedBox(height: 6),
          _DmsServiceCard(
            name: 'Uploader',
            service: dmsServices!.uploadImages,
            onStart: () => onCommand(PiCommand.startUploader),
            onStop: () => onCommand(PiCommand.stopUploader),
            onRestart: () => onCommand(PiCommand.restartUploader),
            isLoading: sendingCommand,
          ),
          const SizedBox(height: 10),
        ],
        // Action buttons
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _ActionChip(
              label: 'Refresh',
              icon: LucideIcons.refreshCw,
              onTap: () => onCommand(PiCommand.dmsStatus),
              isLoading: sendingCommand,
              color: Colors.teal,
            ),
            _ActionChip(
              label: 'Start All',
              icon: LucideIcons.play,
              onTap: () => onCommand(PiCommand.startAllDms),
              isLoading: sendingCommand,
              color: AppColors.success,
            ),
            _ActionChip(
              label: 'Stop All',
              icon: LucideIcons.square,
              onTap: () => onCommand(PiCommand.stopAllDms),
              isLoading: sendingCommand,
              isDanger: true,
            ),
            _ActionChip(
              label: 'Restart All',
              icon: LucideIcons.refreshCw,
              onTap: () => onCommand(PiCommand.restartAllDms),
              isLoading: sendingCommand,
              color: Colors.teal,
            ),
          ],
        ),
      ],
    );
  }
}

/// Individual DMS service status card with controls
class _DmsServiceCard extends StatelessWidget {
  final String name;
  final DmsServiceStatus service;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onRestart;
  final bool isLoading;

  const _DmsServiceCard({
    required this.name,
    required this.service,
    required this.onStart,
    required this.onStop,
    required this.onRestart,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: service.active
            ? AppColors.success.withValues(alpha: 0.08)
            : Colors.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: service.active
              ? AppColors.success.withValues(alpha: 0.3)
              : Colors.grey.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: service.active ? AppColors.success : Colors.grey,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (service.pid != null && service.pid != 0)
                  Text(
                    'PID: ${service.pid}',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 9,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          // Control buttons
          _ServiceControlButton(
            icon: LucideIcons.play,
            color: AppColors.success,
            onTap: service.active ? null : onStart,
            tooltip: 'Start',
            isLoading: isLoading,
          ),
          const SizedBox(width: 4),
          _ServiceControlButton(
            icon: LucideIcons.square,
            color: AppColors.error,
            onTap: service.active ? onStop : null,
            tooltip: 'Stop',
            isLoading: isLoading,
          ),
          const SizedBox(width: 4),
          _ServiceControlButton(
            icon: LucideIcons.refreshCw,
            color: Colors.teal,
            onTap: onRestart,
            tooltip: 'Restart',
            isLoading: isLoading,
          ),
        ],
      ),
    );
  }
}

/// Small control button for individual service actions
class _ServiceControlButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String tooltip;
  final bool isLoading;

  const _ServiceControlButton({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = onTap == null || isLoading;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: isDisabled
                ? Colors.grey.withValues(alpha: 0.1)
                : color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isDisabled
                  ? Colors.grey.withValues(alpha: 0.2)
                  : color.withValues(alpha: 0.3),
            ),
          ),
          child: Center(
            child: Icon(
              icon,
              size: 12,
              color: isDisabled ? Colors.grey : color,
            ),
          ),
        ),
      ),
    );
  }
}

/// OTA Updates section with Update, Rollback, and Backup management
class _OtaSection extends StatelessWidget {
  final bool sendingCommand;
  final Function(PiCommand, {Map<String, dynamic>? params}) onCommand;
  final String? otaVersion;

  const _OtaSection({
    required this.sendingCommand,
    required this.onCommand,
    this.otaVersion,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'OTA Updates',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            if (otaVersion != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.cyan.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'v$otaVersion',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: Colors.cyan,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        // Quick actions row
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _ActionChip(
              label: 'Status',
              icon: LucideIcons.info,
              onTap: () => onCommand(PiCommand.otaStatus),
              isLoading: sendingCommand,
              color: Colors.cyan,
            ),
            _ActionChip(
              label: 'List Backups',
              icon: LucideIcons.archive,
              onTap: () => onCommand(PiCommand.otaListBackups),
              isLoading: sendingCommand,
              color: Colors.cyan,
            ),
            _ActionChip(
              label: 'Cleanup',
              icon: LucideIcons.trash,
              onTap: () => onCommand(PiCommand.otaCleanup),
              isLoading: sendingCommand,
              color: Colors.cyan,
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Advanced actions with dialogs
        Row(
          children: [
            Expanded(
              child: _OtaActionButton(
                label: 'Update',
                icon: LucideIcons.upload,
                color: AppColors.success,
                isLoading: sendingCommand,
                onTap: () => _showUpdateDialog(context),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _OtaActionButton(
                label: 'Rollback',
                icon: LucideIcons.undo,
                color: AppColors.warning,
                isLoading: sendingCommand,
                onTap: () => _showRollbackDialog(context),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showUpdateDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => _OtaUpdateDialog(
        onPrepare: (version, targetDir, packageBase64, checksum) {
          // Send ota_prepare with package data
          onCommand(PiCommand.otaPrepare, params: {
            'version': version,
            'target_dir': targetDir,
            'package': packageBase64,
            'checksum': checksum,
          });
        },
        onApply: () {
          // Send ota_apply command
          onCommand(PiCommand.otaApply);
        },
      ),
    );
  }

  void _showRollbackDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => _OtaRollbackDialog(
        onRollback: (backupName, targetDir) {
          onCommand(PiCommand.otaRollback, params: {
            'backup_name': backupName,
            'target_dir': targetDir,
          });
        },
        onListBackups: () => onCommand(PiCommand.otaListBackups),
      ),
    );
  }
}

/// OTA action button with icon
class _OtaActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isLoading;
  final VoidCallback onTap;

  const _OtaActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog for OTA Update with file upload
class _OtaUpdateDialog extends StatefulWidget {
  final Function(String version, String targetDir, String packageBase64, String checksum) onPrepare;
  final VoidCallback onApply;

  const _OtaUpdateDialog({
    required this.onPrepare,
    required this.onApply,
  });

  @override
  State<_OtaUpdateDialog> createState() => _OtaUpdateDialogState();
}

class _OtaUpdateDialogState extends State<_OtaUpdateDialog> {
  final _versionController = TextEditingController();
  final _targetDirController = TextEditingController(
    text: '/home/satya/Desktop/Updated_codes',
  );
  int _step = 1; // 1: Upload, 2: Configure, 3: Stop Services, 4: Apply, 5: Complete
  
  // File upload state
  String? _selectedFileName;
  int? _selectedFileSize;
  String? _packageBase64;
  String? _checksum;
  bool _isUploading = false;

  @override
  void dispose() {
    _versionController.dispose();
    _targetDirController.dispose();
    super.dispose();
  }
  
  Future<void> _pickFile() async {
    setState(() => _isUploading = true);
    
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['gz', 'tar', 'zip'],
        withData: true,
      );
      
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.bytes != null) {
          final bytes = file.bytes!;
          final base64Content = base64Encode(bytes);
          final checksumDigest = md5.convert(bytes);
          
          setState(() {
            _selectedFileName = file.name;
            _selectedFileSize = bytes.length;
            _packageBase64 = base64Content;
            _checksum = checksumDigest.toString();
            
            // Auto-extract version from filename if possible
            // e.g., update_1.0.1.tar.gz -> 1.0.1
            final versionMatch = RegExp(r'(\d+\.\d+\.\d+)').firstMatch(file.name);
            if (versionMatch != null && _versionController.text.isEmpty) {
              _versionController.text = versionMatch.group(1)!;
            }
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking file: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }
  
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Row(
        children: [
          Icon(LucideIcons.upload, color: AppColors.success, size: 20),
          const SizedBox(width: 8),
          Text(
            'OTA Update',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Step indicator
            _buildStepIndicator(),
            const SizedBox(height: 16),
            // Step content
            if (_step == 1) _buildUploadStep(),
            if (_step == 2) _buildConfigureStep(),
            if (_step == 3) _buildStopServicesStep(),
            if (_step == 4) _buildApplyStep(),
            if (_step == 5) _buildCompleteStep(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: GoogleFonts.inter(color: AppColors.textSecondary),
          ),
        ),
        if (_step < 5)
          ElevatedButton(
            onPressed: _canProceed() ? _nextStep : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            child: Text(
              _getNextButtonLabel(),
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        if (_step == 5)
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Done',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
  
  bool _canProceed() {
    if (_step == 1) return _packageBase64 != null;
    if (_step == 2) return _versionController.text.isNotEmpty;
    return true;
  }
  
  String _getNextButtonLabel() {
    switch (_step) {
      case 1: return 'Next';
      case 2: return 'Prepare Update';
      case 3: return 'Stop & Continue';
      case 4: return 'Apply Update';
      default: return 'Next';
    }
  }

  Widget _buildStepIndicator() {
    return Row(
      children: [
        _buildStepDot(1, 'Upload'),
        _buildStepLine(1),
        _buildStepDot(2, 'Config'),
        _buildStepLine(2),
        _buildStepDot(3, 'Stop'),
        _buildStepLine(3),
        _buildStepDot(4, 'Apply'),
        _buildStepLine(4),
        _buildStepDot(5, 'Done'),
      ],
    );
  }
  
  Widget _buildUploadStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Upload Update Package',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        // File picker area
        InkWell(
          onTap: _isUploading ? null : _pickFile,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _selectedFileName != null 
                  ? AppColors.success.withValues(alpha: 0.1)
                  : Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _selectedFileName != null
                    ? AppColors.success.withValues(alpha: 0.3)
                    : Colors.grey.withValues(alpha: 0.3),
                style: BorderStyle.solid,
              ),
            ),
            child: Column(
              children: [
                if (_isUploading) ...[
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Processing file...',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ] else if (_selectedFileName != null) ...[
                  Icon(LucideIcons.fileCheck, size: 32, color: AppColors.success),
                  const SizedBox(height: 8),
                  Text(
                    _selectedFileName!,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatFileSize(_selectedFileSize!),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(LucideIcons.refreshCw, size: 14),
                    label: Text(
                      'Choose different file',
                      style: GoogleFonts.inter(fontSize: 11),
                    ),
                  ),
                ] else ...[
                  Icon(LucideIcons.uploadCloud, size: 32, color: Colors.grey),
                  const SizedBox(height: 8),
                  Text(
                    'Click to select update package',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Supported: .tar.gz, .tar, .zip',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: AppColors.textSecondary.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_checksum != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.fingerprint, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'MD5: $_checksum',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 9,
                      color: AppColors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.info, size: 14, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Max file size: 50MB. Package should contain the Updated_codes directory.',
                  style: GoogleFonts.inter(fontSize: 10, color: AppColors.primary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepDot(int step, String label) {
    final isActive = _step >= step;
    final isCurrent = _step == step;
    return Column(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? AppColors.success : Colors.grey.withValues(alpha: 0.3),
            border: isCurrent ? Border.all(color: AppColors.success, width: 2) : null,
          ),
          child: Center(
            child: Text(
              '$step',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : Colors.grey,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 9,
            color: isActive ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildStepLine(int afterStep) {
    final isActive = _step > afterStep;
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 16),
        color: isActive ? AppColors.success : Colors.grey.withValues(alpha: 0.3),
      ),
    );
  }

  Widget _buildConfigureStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Configure Update',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _versionController,
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.textPrimary),
          decoration: InputDecoration(
            labelText: 'Version',
            hintText: 'e.g., 1.0.1',
            labelStyle: GoogleFonts.inter(color: AppColors.textSecondary),
            hintStyle: GoogleFonts.inter(color: AppColors.textSecondary.withValues(alpha: 0.5)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _targetDirController,
          style: GoogleFonts.jetBrainsMono(fontSize: 12, color: AppColors.textPrimary),
          decoration: InputDecoration(
            labelText: 'Target Directory',
            labelStyle: GoogleFonts.inter(color: AppColors.textSecondary),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.alertTriangle, size: 16, color: AppColors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Upload the update package via API before proceeding.',
                  style: GoogleFonts.inter(fontSize: 11, color: AppColors.warning),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStopServicesStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Stop DMS Services',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'The following services will be stopped before applying the update:',
          style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 8),
        _buildServiceItem('facial1.service', 'Facial Detection'),
        _buildServiceItem('get_gps_data1.service', 'GPS Data'),
        _buildServiceItem('upload_images.service', 'Image Uploader'),
      ],
    );
  }

  Widget _buildServiceItem(String service, String name) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(LucideIcons.square, size: 14, color: AppColors.error),
          const SizedBox(width: 8),
          Text(
            name,
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textPrimary),
          ),
          const Spacer(),
          Text(
            service,
            style: GoogleFonts.jetBrainsMono(fontSize: 10, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildApplyStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Apply Update',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.checkCircle, size: 16, color: AppColors.success),
                  const SizedBox(width: 8),
                  Text(
                    'Ready to apply',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Version: ${_versionController.text.isEmpty ? "Not specified" : _versionController.text}',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
              ),
              Text(
                'Target: ${_targetDirController.text}',
                style: GoogleFonts.jetBrainsMono(fontSize: 10, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Text(
                'A backup will be created automatically before applying.',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompleteStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Update Complete',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.success,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Icon(LucideIcons.checkCircle, size: 32, color: AppColors.success),
              const SizedBox(height: 8),
              Text(
                'Update applied successfully!',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Version ${_versionController.text} deployed.',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                'DMS services have been restarted.',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _nextStep() {
    setState(() => _step++);
    
    // Execute actions based on step
    if (_step == 2) {
      // After upload, move to config - nothing to do here
    } else if (_step == 3) {
      // Prepare update with file data
      widget.onPrepare(
        _versionController.text, 
        _targetDirController.text,
        _packageBase64!,
        _checksum!,
      );
    } else if (_step == 5) {
      // Apply update
      widget.onApply();
    }
  }
}

/// Dialog for OTA Rollback
class _OtaRollbackDialog extends StatefulWidget {
  final Function(String backupName, String targetDir) onRollback;
  final VoidCallback onListBackups;

  const _OtaRollbackDialog({
    required this.onRollback,
    required this.onListBackups,
  });

  @override
  State<_OtaRollbackDialog> createState() => _OtaRollbackDialogState();
}

class _OtaRollbackDialogState extends State<_OtaRollbackDialog> {
  final _backupNameController = TextEditingController();
  final _targetDirController = TextEditingController(
    text: '/home/satya/Desktop/Updated_codes',
  );

  @override
  void dispose() {
    _backupNameController.dispose();
    _targetDirController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Row(
        children: [
          Icon(LucideIcons.undo, color: AppColors.warning, size: 20),
          const SizedBox(width: 8),
          Text(
            'Rollback to Backup',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // List backups button
            OutlinedButton.icon(
              onPressed: () {
                widget.onListBackups();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Check response panel for backup list')),
                );
              },
              icon: const Icon(LucideIcons.list, size: 14),
              label: Text(
                'List Available Backups',
                style: GoogleFonts.inter(fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.cyan,
                side: const BorderSide(color: Colors.cyan),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _backupNameController,
              style: GoogleFonts.jetBrainsMono(fontSize: 12, color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Backup Name',
                hintText: 'e.g., backup_1.0.0_1703789000.tar.gz',
                labelStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                hintStyle: GoogleFonts.jetBrainsMono(
                  fontSize: 10,
                  color: AppColors.textSecondary.withValues(alpha: 0.5),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _targetDirController,
              style: GoogleFonts.jetBrainsMono(fontSize: 12, color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Target Directory',
                labelStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.alertTriangle, size: 16, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This will replace current files with the backup. DMS services will be stopped during rollback.',
                      style: GoogleFonts.inter(fontSize: 11, color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: GoogleFonts.inter(color: AppColors.textSecondary),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            if (_backupNameController.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please enter backup name')),
              );
              return;
            }
            widget.onRollback(_backupNameController.text, _targetDirController.text);
            Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.warning,
            foregroundColor: Colors.white,
          ),
          child: Text(
            'Rollback',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _ActionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isLoading;
  final bool isDanger;
  final Color? color;

  const _ActionChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isLoading = false,
    this.isDanger = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final chipColor = isDanger ? AppColors.error : (color ?? AppColors.primary);
    final isDisabled = isLoading;
    
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDisabled 
                ? Colors.grey.withValues(alpha: 0.05)
                : chipColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDisabled 
                  ? Colors.grey.withValues(alpha: 0.2)
                  : chipColor.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLoading)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.grey,
                  ),
                )
              else
                Icon(icon, size: 14, color: chipColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isDisabled ? Colors.grey : chipColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Result banner for command feedback
class _ResultBanner extends StatelessWidget {
  final String message;
  final bool isSuccess;

  const _ResultBanner({
    required this.message,
    required this.isSuccess,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSuccess ? AppColors.success : AppColors.error;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(
            isSuccess ? LucideIcons.checkCircle : LucideIcons.alertCircle,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Widget to display command response from Pi device
class _CommandResponseCard extends StatefulWidget {
  final CommandResponseModel response;

  const _CommandResponseCard({required this.response});

  @override
  State<_CommandResponseCard> createState() => _CommandResponseCardState();
}

class _CommandResponseCardState extends State<_CommandResponseCard> {
  bool _downloadTriggered = false;

  CommandResponseModel get response => widget.response;

  bool get _isLogsResponse => response.response.containsKey('lines') && response.response['lines'] is List;
  bool get _isServicesResponse => response.response.containsKey('services') && response.response['services'] is List;
  bool get _isGroupStatusResponse => response.response.containsKey('group') && response.response.containsKey('results');
  bool get _isDownloadFileResponse => response.command == 'download_file' && 
      response.response.containsKey('content') && 
      response.response['success'] == true;
  bool get _isPingResponse => response.command == 'ping';
  bool get _isRebootResponse => response.command == 'reboot';
  bool get _isServiceActionResponse => response.command.contains('start') || 
      response.command.contains('stop') || 
      response.command.contains('restart');

  @override
  void initState() {
    super.initState();
    // Auto-trigger download for download_file responses
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDownloadFileResponse && !_downloadTriggered) {
        _triggerFileDownload();
      }
    });
  }

  void _triggerFileDownload() {
    if (_downloadTriggered) return;
    setState(() => _downloadTriggered = true);
    
    try {
      final content = response.response['content'] as String;
      final filename = response.response['filename'] as String? ?? 'downloaded_file';
      final bytes = base64Decode(content);
      
      // Create blob and trigger download
      final blob = html.Blob([bytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', filename)
        ..click();
      html.Url.revokeObjectUrl(url);
    } catch (e) {
      debugPrint('Failed to trigger download: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Special handling for download file response
    if (_isDownloadFileResponse) {
      return _buildDownloadResponse(context);
    }
    // Special handling for logs response
    if (_isLogsResponse) {
      return _buildLogsResponse(context);
    }
    // Special handling for services list response
    if (_isServicesResponse) {
      return _buildServicesResponse(context);
    }
    // Special handling for group status response (DMS status)
    if (_isGroupStatusResponse) {
      return _buildGroupStatusResponse(context);
    }
    // User-friendly ping response
    if (_isPingResponse) {
      return _buildPingResponse(context);
    }
    // User-friendly reboot response
    if (_isRebootResponse) {
      return _buildRebootResponse(context);
    }
    // User-friendly service action response
    if (_isServiceActionResponse) {
      return _buildServiceActionResponse(context);
    }

    return _buildFriendlyGenericResponse(context);
  }

  Widget _buildFriendlyGenericResponse(BuildContext context) {
    final success = response.response['success'] == true;
    final color = success ? AppColors.success : AppColors.error;
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  success ? LucideIcons.checkCircle : LucideIcons.alertCircle,
                  size: 20,
                  color: color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      success ? 'Command Successful' : 'Command Failed',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                    Text(
                      _formatTimestamp(response.timestamp),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (response.response.containsKey('message')) ...[
            const SizedBox(height: 12),
            Text(
              response.response['message'].toString(),
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (response.response.containsKey('error')) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.alertTriangle, size: 16, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      response.response['error'].toString(),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPingResponse(BuildContext context) {
    final status = response.response['status'];
    final uptime = response.response['uptime'];
    final isOnline = status == 'pong';
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isOnline ? LucideIcons.wifi : LucideIcons.wifiOff,
              size: 28,
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isOnline ? 'Device is Online' : 'Device Offline',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Connection verified successfully',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (uptime != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Running for $uptime',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRebootResponse(BuildContext context) {
    final status = response.response['status'];
    final delay = response.response['delay'];
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              LucideIcons.refreshCw,
              size: 28,
              color: AppColors.warning,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Device Restarting',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'The device will restart in ${delay ?? 3} seconds',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Please wait 1-2 minutes for the device to come back online.',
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
    );
  }

  Widget _buildServiceActionResponse(BuildContext context) {
    final success = response.response['success'] == true;
    final action = response.response['action']?.toString() ?? response.command;
    final service = response.response['service']?.toString() ?? '';
    final message = response.response['message']?.toString() ?? '';
    final color = success ? AppColors.success : AppColors.error;
    
    String friendlyAction = action;
    IconData actionIcon = LucideIcons.settings;
    
    if (action.contains('start')) {
      friendlyAction = 'Started';
      actionIcon = LucideIcons.play;
    } else if (action.contains('stop')) {
      friendlyAction = 'Stopped';
      actionIcon = LucideIcons.square;
    } else if (action.contains('restart')) {
      friendlyAction = 'Restarted';
      actionIcon = LucideIcons.refreshCw;
    }
    
    String friendlyService = service;
    if (service.contains('facial')) friendlyService = 'Facial Detection';
    else if (service.contains('gps')) friendlyService = 'GPS Data';
    else if (service.contains('upload')) friendlyService = 'Image Uploader';
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              success ? actionIcon : LucideIcons.alertCircle,
              size: 28,
              color: color,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  success ? 'Service $friendlyAction' : 'Action Failed',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  friendlyService.isNotEmpty 
                      ? '$friendlyService service has been ${friendlyAction.toLowerCase()}'
                      : message,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadResponse(BuildContext context) {
    final filename = response.response['filename'] as String? ?? 'file';
    final size = response.response['size'] as int? ?? 0;
    final checksum = response.response['checksum'] as String? ?? '';
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.download, size: 16, color: Colors.green),
              const SizedBox(width: 8),
              Text(
                'File Downloaded',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.green,
                ),
              ),
              const Spacer(),
              Icon(
                _downloadTriggered ? LucideIcons.checkCircle : LucideIcons.loader,
                size: 16,
                color: Colors.green,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildResponseRow('filename', filename),
          _buildResponseRow('size', '$size bytes'),
          if (checksum.isNotEmpty) _buildResponseRow('checksum', checksum),
          const SizedBox(height: 8),
          if (!_downloadTriggered)
            ElevatedButton.icon(
              onPressed: _triggerFileDownload,
              icon: const Icon(LucideIcons.download, size: 14),
              label: const Text('Download Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            )
          else
            Text(
              '✓ File saved to Downloads',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.green,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildServicesResponse(BuildContext context) {
    final services = response.response['services'] as List;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.layers, size: 16, color: Colors.teal),
              const SizedBox(width: 8),
              Text(
                'Services Status',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.teal,
                ),
              ),
              const Spacer(),
              Text(
                '${services.length} services',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...services.map((svc) => _buildServiceItem(svc as Map<String, dynamic>)),
        ],
      ),
    );
  }

  Widget _buildGroupStatusResponse(BuildContext context) {
    final group = response.response['group'] as String? ?? 'DMS';
    final results = response.response['results'] as List? ?? [];
    final success = response.response['success'] as bool? ?? true;
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                success ? LucideIcons.checkCircle : LucideIcons.alertCircle,
                size: 16,
                color: success ? Colors.teal : AppColors.error,
              ),
              const SizedBox(width: 8),
              Text(
                'Group: ${group.toUpperCase()}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.teal,
                ),
              ),
              const Spacer(),
              Text(
                '${results.length} services',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...results.map((r) => _buildServiceResultItem(r as Map<String, dynamic>)),
        ],
      ),
    );
  }

  Widget _buildServiceItem(Map<String, dynamic> svc) {
    final name = svc['name'] as String? ?? 'Unknown';
    final active = svc['active'] as bool? ?? false;
    final enabled = svc['enabled'] as bool? ?? false;
    final status = svc['status'] as String? ?? 'unknown';
    final pid = svc['pid'];
    
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: active ? AppColors.success.withValues(alpha: 0.08) : Colors.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: active ? AppColors.success.withValues(alpha: 0.3) : Colors.grey.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? AppColors.success : Colors.grey,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  status,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (pid != null && pid != 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'PID: $pid',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 9,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: enabled ? Colors.blue.withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              enabled ? 'Enabled' : 'Disabled',
              style: GoogleFonts.inter(
                fontSize: 9,
                fontWeight: FontWeight.w500,
                color: enabled ? Colors.blue : Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceResultItem(Map<String, dynamic> result) {
    final service = result['service'] as String? ?? 'Unknown';
    final success = result['success'] as bool? ?? false;
    final message = result['message'] as String? ?? '';
    
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: success ? AppColors.success.withValues(alpha: 0.08) : AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(
            success ? LucideIcons.checkCircle : LucideIcons.xCircle,
            size: 14,
            color: success ? AppColors.success : AppColors.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogsResponse(BuildContext context) {
    final lines = (response.response['lines'] as List).cast<String>();
    final service = response.response['service'] as String? ?? 'unknown';
    final count = response.response['count'] as int? ?? lines.length;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.fileText,
                size: 16,
                color: Colors.green.shade400,
              ),
              const SizedBox(width: 8),
              Text(
                'Logs: $service',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade400,
                ),
              ),
              const Spacer(),
              Text(
                '$count lines',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 10,
                  color: Colors.grey.shade500,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _showFullLogs(context, service, lines),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade800,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.maximize2, size: 12, color: Colors.grey.shade400),
                      const SizedBox(width: 4),
                      Text(
                        'Expand',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Show last 10 lines preview
          Container(
            constraints: const BoxConstraints(maxHeight: 150),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: lines.reversed.take(10).toList().reversed.map((line) => Text(
                  line,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 10,
                    color: _getLogColor(line),
                    height: 1.4,
                  ),
                )).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getLogColor(String line) {
    final lower = line.toLowerCase();
    if (lower.contains('error') || lower.contains('failed') || lower.contains('exception')) {
      return Colors.red.shade400;
    }
    if (lower.contains('warning') || lower.contains('warn')) {
      return Colors.orange.shade400;
    }
    if (lower.contains('info')) {
      return Colors.blue.shade300;
    }
    return Colors.grey.shade400;
  }

  void _showFullLogs(BuildContext context, String service, List<String> lines) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.grey.shade900,
        child: Container(
          width: 800,
          height: 600,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.fileText, size: 20, color: Colors.green.shade400),
                  const SizedBox(width: 12),
                  Text(
                    'Logs: $service',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade400,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${lines.length} lines',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(LucideIcons.x, color: Colors.grey.shade400),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectionArea(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: lines.length,
                      itemBuilder: (context, index) {
                        final line = lines[index];
                        return Text(
                          line,
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 11,
                            color: _getLogColor(line),
                            height: 1.5,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResponseRow(String key, dynamic value) {
    String displayValue;
    if (value is Map) {
      displayValue = value.entries.map((e) => '${e.key}: ${e.value}').join(', ');
    } else if (value is List) {
      displayValue = value.join(', ');
    } else {
      displayValue = value.toString();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              _formatKey(key),
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              displayValue,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatKey(String key) {
    return key.replaceAll('_', ' ').split(' ').map((w) => 
      w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : ''
    ).join(' ');
  }

  String _formatTimestamp(int timestamp) {
    if (timestamp == 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}

/// Widget to display command history
class _CommandHistorySection extends StatelessWidget {
  final List<CommandHistoryEntry> history;

  const _CommandHistorySection({required this.history});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              LucideIcons.history,
              size: 16,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              'Recent Commands',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...history.take(5).map((entry) => _HistoryItem(entry: entry)),
      ],
    );
  }
}

class _HistoryItem extends StatelessWidget {
  final CommandHistoryEntry entry;

  const _HistoryItem({required this.entry});

  @override
  Widget build(BuildContext context) {
    final sentTime = DateTime.fromMillisecondsSinceEpoch(entry.sentAt * 1000);
    final timeAgo = _formatTimeAgo(sentTime);
    final responseTime = entry.responseTime;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          // Status icon
          Icon(
            entry.success ? LucideIcons.checkCircle2 : 
              (entry.respondAt != null ? LucideIcons.xCircle : LucideIcons.clock),
            size: 14,
            color: entry.success ? AppColors.success : 
              (entry.respondAt != null ? AppColors.error : AppColors.warning),
          ),
          const SizedBox(width: 8),
          // Command name
          Expanded(
            child: Text(
              entry.command.replaceAll('_', ' ').toUpperCase(),
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          // Response time
          if (responseTime != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${responseTime.inMilliseconds}ms',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: AppColors.success,
                ),
              ),
            ),
          const SizedBox(width: 8),
          // Time ago
          Text(
            timeAgo,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

/// Widget to display system metrics
class _SystemMetricsCard extends StatelessWidget {
  final SystemMetricsModel metrics;

  const _SystemMetricsCard({required this.metrics});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.activity,
                size: 14,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'System Metrics',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Icon(
                LucideIcons.refreshCw,
                size: 10,
                color: AppColors.textSecondary.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 4),
              Text(
                _formatUpdatedAt(metrics.updatedAt),
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _MetricItem(
                icon: LucideIcons.cpu,
                label: 'CPU',
                value: '${metrics.cpuPercent.toStringAsFixed(1)}%',
                color: _getPercentColor(metrics.cpuPercent),
              )),
              Expanded(child: _MetricItem(
                icon: LucideIcons.thermometer,
                label: 'Temp',
                value: '${metrics.cpuTemp.toStringAsFixed(1)}°C',
                color: _getTempColor(metrics.cpuTemp),
              )),
              Expanded(child: _MetricItem(
                icon: LucideIcons.memoryStick,
                label: 'RAM',
                value: '${metrics.memPercent.toStringAsFixed(0)}%',
                color: _getPercentColor(metrics.memPercent),
              )),
              Expanded(child: _MetricItem(
                icon: LucideIcons.hardDrive,
                label: 'Disk',
                value: '${metrics.diskPercent.toStringAsFixed(0)}%',
                color: _getPercentColor(metrics.diskPercent),
              )),
            ],
          ),
        ],
      ),
    );
  }

  Color _getPercentColor(double percent) {
    if (percent >= 90) return AppColors.error;
    if (percent >= 70) return AppColors.warning;
    return AppColors.success;
  }

  Color _getTempColor(double temp) {
    if (temp >= 80) return AppColors.error;
    if (temp >= 60) return AppColors.warning;
    return AppColors.success;
  }

  String _formatUpdatedAt(int timestamp) {
    if (timestamp == 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}

