import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/ota_models.dart';
import '../../domain/entities/pi_device.dart';
import '../bloc/ota_bloc.dart';

class OTAManagementWidget extends StatefulWidget {
  final List<PiDevice> devices;

  const OTAManagementWidget({super.key, required this.devices});

  @override
  State<OTAManagementWidget> createState() => _OTAManagementWidgetState();
}

class _OTAManagementWidgetState extends State<OTAManagementWidget> {
  @override
  void initState() {
    super.initState();
    context.read<OTABloc>().add(const LoadOTAFiles());
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OTABloc, OTAState>(
      listener: (context, state) {
        if (state is OTAUploadSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('File "${state.file.name}" uploaded successfully'),
              backgroundColor: AppColors.success,
            ),
          );
        } else if (state is OTADeleteSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File deleted successfully'),
              backgroundColor: AppColors.success,
            ),
          );
        } else if (state is OTADeploySuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Deployed to ${state.deployments.length} device(s)',
              ),
              backgroundColor: AppColors.success,
            ),
          );
          // Reload OTA files list after deploy
          context.read<OTABloc>().add(const LoadOTAFiles());
        } else if (state is OTAUpdateTriggered) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.success,
            ),
          );
        } else if (state is OTAError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      builder: (context, state) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, state),
              const SizedBox(height: 16),
              Expanded(child: _buildContent(context, state)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, OTAState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                LucideIcons.upload,
                color: AppColors.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Software Updates',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Upload and deploy updates to your devices',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () =>
                  context.read<OTABloc>().add(const LoadOTAFiles()),
              icon: Icon(
                LucideIcons.refreshCw,
                size: 18,
                color: state is OTALoading
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
              ),
              tooltip: 'Refresh list',
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Action buttons row
        Row(
          children: [
            Expanded(
              child: _ActionCard(
                icon: LucideIcons.upload,
                title: 'Upload New File',
                subtitle: 'Add a new update file',
                color: AppColors.primary,
                isLoading: state is OTAUploading,
                onTap: state is OTAUploading
                    ? null
                    : () => _showUploadDialog(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionCard(
                icon: LucideIcons.history,
                title: 'Restore Backup',
                subtitle: 'Revert to previous version',
                color: AppColors.warning,
                onTap: () => _showRollbackDialog(context),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, OTAState state) {
    if (state is OTALoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state is OTAFilesLoaded) {
      if (state.files.isEmpty) {
        return _buildEmptyState();
      }
      return _buildFilesList(context, state.files);
    }

    if (state is OTAError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.alertCircle, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              state.message,
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () =>
                  context.read<OTABloc>().add(const LoadOTAFiles()),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return _buildEmptyState();
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.package,
              size: 48,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'No Update Files Yet',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Upload your first update file to get started.\nYou can then deploy it to your devices.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.lightbulb, size: 20, color: AppColors.primary),
                const SizedBox(width: 12),
                Text(
                  'Tip: Click "Upload New File" above to add an update',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilesList(BuildContext context, List<OTAFile> files) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Icon(LucideIcons.files, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Text(
                'Available Updates (${files.length})',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: files.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) =>
                _buildFileCard(context, files[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildFileCard(BuildContext context, OTAFile file) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildFileIcon(file.type),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            file.name,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (file.version != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Version ${file.version}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    // File info row with icons
                    Row(
                      children: [
                        _InfoChip(
                          icon: LucideIcons.hardDrive,
                          label: file.formattedSize,
                        ),
                        const SizedBox(width: 12),
                        _InfoChip(
                          icon: LucideIcons.calendar,
                          label: _formatDate(file.createdAt),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (file.targetPath != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.folderOpen,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Install location: ${file.targetPath}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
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
          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showDeployDialog(context, file),
                  icon: Icon(LucideIcons.send, size: 16),
                  label: const Text('Deploy to Device'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.success,
                    side: BorderSide(color: AppColors.success),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => _confirmDelete(context, file),
                icon: Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: AppColors.error,
                ),
                tooltip: 'Delete this file',
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.error.withValues(alpha: 0.1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFileIcon(OTAFileType type) {
    IconData icon;
    Color color;
    String label;

    switch (type) {
      case OTAFileType.bundle:
        icon = LucideIcons.archive;
        color = AppColors.success;
        label = 'BDL';
        break;
      case OTAFileType.package:
        icon = LucideIcons.package;
        color = AppColors.primary;
        label = 'PKG';
        break;
      case OTAFileType.singleFile:
        icon = LucideIcons.fileCode;
        color = AppColors.info;
        label = 'FILE';
        break;
      case OTAFileType.config:
        icon = LucideIcons.settings;
        color = AppColors.warning;
        label = 'CFG';
        break;
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22, color: color),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 8,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return DateFormat('MMM d, yyyy HH:mm').format(date);
  }

  void _showUploadDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => _UploadOTADialog(
        onUpload:
            (
              filePath,
              fileBytes,
              filename,
              version,
              type,
              targetPath,
              description,
            ) {
              context.read<OTABloc>().add(
                UploadOTAFile(
                  filePath: filePath,
                  fileBytes: fileBytes,
                  filename: filename,
                  version: version,
                  type: type,
                  targetPath: targetPath,
                  description: description,
                ),
              );
              Navigator.pop(dialogContext);
            },
      ),
    );
  }

  void _showDeployDialog(BuildContext context, OTAFile file) {
    showDialog(
      context: context,
      builder: (dialogContext) => _DeployOTADialog(
        file: file,
        devices: widget.devices,
        onDeploy: (deviceIds) {
          context.read<OTABloc>().add(
            DeployOTAFile(otaFileId: file.id, deviceIds: deviceIds),
          );
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  void _showRollbackDialog(BuildContext context) {
    final bloc = context.read<OTABloc>();
    showDialog(
      context: context,
      builder: (dialogContext) => BlocProvider.value(
        value: bloc,
        child: _RollbackDialog(
          devices: widget.devices,
          onRollback: (deviceId, backupName, targetDir) {
            bloc.add(
              RollbackOTA(
                deviceId: deviceId,
                backupName: backupName,
                targetDir: targetDir,
              ),
            );
            Navigator.pop(dialogContext);
          },
        ),
      ),
    );
  }

  void _showCheckUpdatesDialog(BuildContext context) {
    final bloc = context.read<OTABloc>();
    showDialog(
      context: context,
      builder: (dialogContext) => BlocProvider.value(
        value: bloc,
        child: _CheckUpdatesDialog(
          devices: widget.devices,
          onCheckUpdates: (deviceId) {
            bloc.add(CheckForUpdates(deviceId: deviceId));
          },
          onTriggerUpdate: (deviceDbId, update) {
            bloc.add(TriggerUpdate(deviceDbId: deviceDbId, update: update));
            Navigator.pop(dialogContext);
          },
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, OTAFile file) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(
          'Delete OTA File',
          style: GoogleFonts.inter(color: AppColors.textPrimary),
        ),
        content: Text(
          'Are you sure you want to delete "${file.name}"? This action cannot be undone.',
          style: GoogleFonts.inter(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              context.read<OTABloc>().add(DeleteOTAFile(file.id));
              Navigator.pop(dialogContext);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _UploadOTADialog extends StatefulWidget {
  final Function(
    String? filePath,
    Uint8List? fileBytes,
    String filename,
    String? version,
    String type,
    String? targetPath,
    String? description,
  )
  onUpload;

  const _UploadOTADialog({required this.onUpload});

  @override
  State<_UploadOTADialog> createState() => _UploadOTADialogState();
}

class _UploadOTADialogState extends State<_UploadOTADialog> {
  final _versionController = TextEditingController();
  final _targetPathController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _selectedFilePath;
  Uint8List? _selectedFileBytes;
  String? _selectedFileName;
  int? _selectedFileSize;
  String _selectedType = 'single_file';
  bool _isLoading = false;

  @override
  void dispose() {
    _versionController.dispose();
    _targetPathController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() => _isLoading = true);
    try {
      final result = await FilePicker.platform.pickFiles(withData: true);
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        setState(() {
          // On web, path is not available - only use bytes
          // On native, both path and bytes are available
          _selectedFileBytes = file.bytes;
          _selectedFileName = file.name;
          _selectedFileSize = file.size;

          // Only access path on non-web platforms
          if (!kIsWeb) {
            _selectedFilePath = file.path;
          } else {
            _selectedFilePath = null;
          }

          if (file.name.endsWith('.tar.gz') || file.name.endsWith('.zip')) {
            _selectedType = 'package';
          } else if (file.name.endsWith('.json') ||
              file.name.endsWith('.yaml') ||
              file.name.endsWith('.yml')) {
            _selectedType = 'config';
          } else {
            _selectedType = 'single_file';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error picking file: $e')));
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  LucideIcons.upload,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload Update File',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Add a new software update file',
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
        ],
      ),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Step 1: Select file
              _buildStepHeader(
                1,
                'Select File',
                'Choose the update file from your computer',
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _isLoading ? null : _pickFile,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: _selectedFileName != null
                        ? AppColors.success.withValues(alpha: 0.08)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selectedFileName != null
                          ? AppColors.success
                          : AppColors.border,
                      width: _selectedFileName != null ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      if (_isLoading)
                        const CircularProgressIndicator()
                      else if (_selectedFileName != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.checkCircle,
                            size: 32,
                            color: AppColors.success,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'File Selected',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.success,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _selectedFileName!,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatFileSize(_selectedFileSize!),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _pickFile,
                          icon: Icon(LucideIcons.refreshCw, size: 14),
                          label: Text('Choose Different File'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.textSecondary,
                          ),
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.uploadCloud,
                            size: 36,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Click to Browse Files',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Supported: .py, .json, .yaml, .tar.gz',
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
              const SizedBox(height: 20),
              // Step 2: Configure
              _buildStepHeader(
                2,
                'Configure Update',
                'Set version and install location',
              ),
              const SizedBox(height: 12),
              // Version field
              _buildFieldLabel(
                'Version Number',
                'Optional - helps track updates',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _versionController,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'e.g., 1.0.1',
                  hintStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _buildFieldLabel(
                'Install Location',
                'Where the file will be saved on device',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _targetPathController,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: '/home/satya/Desktop/Updated_codes/',
                  hintStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                  prefixIcon: Icon(
                    LucideIcons.folderOpen,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _buildFieldLabel(
                'Description',
                'Optional - describe what this update does',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _descriptionController,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'e.g., Bug fix for LED blinking',
                  hintStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Info box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.info.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.info, size: 18, color: AppColors.info),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'A backup will be created automatically before installing the update.',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.info,
                        ),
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
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: GoogleFonts.inter(color: AppColors.textSecondary),
          ),
        ),
        ElevatedButton.icon(
          onPressed:
              (_selectedFilePath != null || _selectedFileBytes != null) &&
                  _selectedFileName != null
              ? () => widget.onUpload(
                  _selectedFilePath,
                  _selectedFileBytes,
                  _selectedFileName!,
                  _versionController.text.isNotEmpty
                      ? _versionController.text
                      : null,
                  _selectedType,
                  _targetPathController.text.isNotEmpty
                      ? _targetPathController.text
                      : null,
                  _descriptionController.text.isNotEmpty
                      ? _descriptionController.text
                      : null,
                )
              : null,
          icon: Icon(LucideIcons.upload, size: 16),
          label: Text(
            'Upload File',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildStepHeader(int step, String title, String subtitle) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '$step',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label, String hint) {
    return Row(
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          hint,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _DeployOTADialog extends StatefulWidget {
  final OTAFile file;
  final List<PiDevice> devices;
  final Function(List<int> deviceIds) onDeploy;

  const _DeployOTADialog({
    required this.file,
    required this.devices,
    required this.onDeploy,
  });

  @override
  State<_DeployOTADialog> createState() => _DeployOTADialogState();
}

class _DeployOTADialogState extends State<_DeployOTADialog> {
  final Set<int> _selectedDeviceIds = {};
  bool _selectAll = false;

  /// Devices that are online and NOT already deployed
  List<PiDevice> get _availableDevices => widget.devices
      .where((d) => d.isOnline && !widget.file.deployedDeviceIds.contains(d.id))
      .toList();

  /// Devices that have active (in-progress) deployments - cannot re-deploy
  List<PiDevice> get _deployedDevices => widget.devices
      .where((d) => widget.file.deployedDeviceIds.contains(d.id))
      .toList();

  /// Devices that have completed deployments (success/failed/rolled_back) - can re-deploy
  List<PiDevice> get _previouslyDeployedDevices {
    final completedDeviceIds = widget.file.deployments
        .where(
          (d) =>
              d.status == OTADeploymentStatus.success ||
              d.status == OTADeploymentStatus.failed ||
              d.status == OTADeploymentStatus.rolledBack,
        )
        .map((d) => d.deviceId)
        .toSet();
    return widget.devices
        .where(
          (d) =>
              completedDeviceIds.contains(d.id) &&
              !widget.file.deployedDeviceIds.contains(d.id),
        )
        .toList();
  }

  List<PiDevice> get _offlineDevices => widget.devices
      .where(
        (d) => !d.isOnline && !widget.file.deployedDeviceIds.contains(d.id),
      )
      .toList();

  OTADeploymentStatus? _getDeviceDeploymentStatus(int deviceId) {
    final deployment = widget.file.deployments
        .where((d) => d.deviceId == deviceId)
        .toList();
    if (deployment.isEmpty) return null;
    return deployment.last.status;
  }

  Color _getStatusColor(OTADeploymentStatus? status) {
    switch (status) {
      case OTADeploymentStatus.success:
        return AppColors.success;
      case OTADeploymentStatus.pending:
      case OTADeploymentStatus.downloading:
      case OTADeploymentStatus.applying:
        return AppColors.warning;
      case OTADeploymentStatus.failed:
      case OTADeploymentStatus.rolledBack:
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  String _getStatusLabel(OTADeploymentStatus? status) {
    switch (status) {
      case OTADeploymentStatus.success:
        return 'Installed';
      case OTADeploymentStatus.pending:
        return 'Pending';
      case OTADeploymentStatus.downloading:
        return 'Downloading';
      case OTADeploymentStatus.applying:
        return 'Applying';
      case OTADeploymentStatus.failed:
        return 'Failed';
      case OTADeploymentStatus.rolledBack:
        return 'Rolled Back';
      default:
        return 'Unknown';
    }
  }

  void _toggleSelectAll(bool? value) {
    setState(() {
      _selectAll = value ?? false;
      if (_selectAll) {
        _selectedDeviceIds.addAll(_availableDevices.map((d) => d.id));
      } else {
        _selectedDeviceIds.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  LucideIcons.send,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Deploy Update',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Send update to selected devices',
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
        ],
      ),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.file, size: 20, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.file.name,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (widget.file.targetPath != null)
                          Text(
                            'Target: ${widget.file.targetPath}',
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
            ),
            const SizedBox(height: 16),
            // Select devices header with select all
            Row(
              children: [
                Icon(
                  LucideIcons.monitor,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Select Devices',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                if (_availableDevices.isNotEmpty)
                  TextButton(
                    onPressed: () => _toggleSelectAll(!_selectAll),
                    child: Text(
                      _selectAll ? 'Deselect All' : 'Select All Available',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // In-progress deployments (cannot re-deploy)
            if (_deployedDevices.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.loader,
                          size: 16,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'In Progress (${_deployedDevices.length})',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _deployedDevices.map((device) {
                        final status = _getDeviceDeploymentStatus(device.id);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                device.deviceId,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: _getStatusColor(
                                    status,
                                  ).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  _getStatusLabel(status),
                                  style: GoogleFonts.inter(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: _getStatusColor(status),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Previously deployed (can re-deploy)
            if (_previouslyDeployedDevices.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.textSecondary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.textSecondary.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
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
                          'Previously Deployed - Can Re-deploy (${_previouslyDeployedDevices.length})',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _previouslyDeployedDevices.map((device) {
                        final status = _getDeviceDeploymentStatus(device.id);
                        final isSelected = _selectedDeviceIds.contains(
                          device.id,
                        );
                        return GestureDetector(
                          onTap: device.isOnline
                              ? () {
                                  setState(() {
                                    if (isSelected) {
                                      _selectedDeviceIds.remove(device.id);
                                    } else {
                                      _selectedDeviceIds.add(device.id);
                                    }
                                  });
                                }
                              : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary.withValues(alpha: 0.2)
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: isSelected
                                  ? Border.all(color: AppColors.primary)
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (device.isOnline)
                                  Icon(
                                    isSelected
                                        ? LucideIcons.checkSquare
                                        : LucideIcons.square,
                                    size: 14,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                  ),
                                if (device.isOnline) const SizedBox(width: 4),
                                Text(
                                  device.deviceId,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: device.isOnline
                                        ? AppColors.textPrimary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(
                                      status,
                                    ).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    _getStatusLabel(status),
                                    style: GoogleFonts.inter(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                      color: _getStatusColor(status),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Available devices (online and not deployed)
            if (_availableDevices.isNotEmpty) ...[
              Text(
                'Available (${_availableDevices.length})',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                constraints: const BoxConstraints(maxHeight: 150),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _availableDevices.length,
                  itemBuilder: (context, index) {
                    final device = _availableDevices[index];
                    final isSelected = _selectedDeviceIds.contains(device.id);
                    return CheckboxListTile(
                      value: isSelected,
                      onChanged: (value) {
                        setState(() {
                          if (value == true) {
                            _selectedDeviceIds.add(device.id);
                          } else {
                            _selectedDeviceIds.remove(device.id);
                            _selectAll = false;
                          }
                        });
                      },
                      title: Text(
                        device.deviceId,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      secondary: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Ready',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: AppColors.success,
                    );
                  },
                ),
              ),
            ],
            // Offline devices (disabled)
            if (_offlineDevices.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Offline (${_offlineDevices.length})',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: _offlineDevices
                      .map(
                        (device) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.monitorOff,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                device.deviceId,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'Unavailable',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            // Selection summary
            if (_selectedDeviceIds.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.checkCircle,
                      size: 16,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_selectedDeviceIds.length} device${_selectedDeviceIds.length > 1 ? 's' : ''} will receive this update',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
        ElevatedButton.icon(
          onPressed: _selectedDeviceIds.isNotEmpty
              ? () => widget.onDeploy(_selectedDeviceIds.toList())
              : null,
          icon: Icon(LucideIcons.send, size: 16),
          label: Text(
            _selectedDeviceIds.isEmpty
                ? 'Select Devices'
                : 'Deploy to ${_selectedDeviceIds.length} Device${_selectedDeviceIds.length > 1 ? 's' : ''}',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.success,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
      ],
    );
  }
}

class _RollbackDialog extends StatefulWidget {
  final List<PiDevice> devices;
  final Function(int deviceId, String backupName, String targetDir) onRollback;

  const _RollbackDialog({required this.devices, required this.onRollback});

  @override
  State<_RollbackDialog> createState() => _RollbackDialogState();
}

class _RollbackDialogState extends State<_RollbackDialog> {
  final _targetDirController = TextEditingController(
    text: '/home/satya/Desktop/Updated_codes/',
  );

  int? _selectedDeviceId;
  List<String> _backups = [];
  String? _selectedBackup;
  bool _isLoadingBackups = false;
  String? _error;

  @override
  void dispose() {
    _targetDirController.dispose();
    super.dispose();
  }

  Future<void> _loadBackups() async {
    if (_selectedDeviceId == null) return;

    setState(() {
      _isLoadingBackups = true;
      _error = null;
      _backups = [];
      _selectedBackup = null;
    });

    // Trigger load backups via BLoC
    context.read<OTABloc>().add(LoadBackups(deviceId: _selectedDeviceId!));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<OTABloc, OTAState>(
      listener: (context, state) {
        if (state is OTABackupsLoaded) {
          setState(() {
            _backups = state.backups;
            _isLoadingBackups = false;
          });
        } else if (state is OTAError) {
          setState(() {
            _error = state.message;
            _isLoadingBackups = false;
          });
        } else if (state is OTARollbackSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Rollback successful'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      },
      child: AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Row(
          children: [
            Icon(LucideIcons.rotateCcw, color: AppColors.warning, size: 20),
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
              Text(
                'Select Device',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _selectedDeviceId,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                hint: Text(
                  'Select a device',
                  style: GoogleFonts.inter(color: AppColors.textSecondary),
                ),
                items: widget.devices.where((d) => d.isOnline).map((device) {
                  return DropdownMenuItem<int>(
                    value: device.id,
                    child: Text(
                      device.deviceId,
                      style: GoogleFonts.inter(color: AppColors.textPrimary),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedDeviceId = value;
                    _backups = [];
                    _selectedBackup = null;
                  });
                  if (value != null) {
                    _loadBackups();
                  }
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Available Backups',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (_isLoadingBackups)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                Text(
                  _error!,
                  style: GoogleFonts.inter(
                    color: AppColors.error,
                    fontSize: 12,
                  ),
                )
              else if (_backups.isEmpty && _selectedDeviceId != null)
                Text(
                  'No backups found',
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                )
              else if (_backups.isNotEmpty)
                Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListView.builder(
                    itemCount: _backups.length,
                    itemBuilder: (context, index) {
                      final backup = _backups[index];
                      return RadioListTile<String>(
                        value: backup,
                        groupValue: _selectedBackup,
                        onChanged: (value) {
                          setState(() => _selectedBackup = value);
                        },
                        title: Text(
                          backup,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        dense: true,
                        activeColor: AppColors.warning,
                      );
                    },
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                'Target Directory',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _targetDirController,
                style: GoogleFonts.sourceCodePro(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  hintText: '/path/to/restore/',
                  hintStyle: GoogleFonts.sourceCodePro(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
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
            onPressed:
                _selectedDeviceId != null &&
                    _selectedBackup != null &&
                    _targetDirController.text.isNotEmpty
                ? () => widget.onRollback(
                    _selectedDeviceId!,
                    _selectedBackup!,
                    _targetDirController.text,
                  )
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warning,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Restore Backup',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Check for Updates Dialog
class _CheckUpdatesDialog extends StatefulWidget {
  final List<PiDevice> devices;
  final Function(String deviceId) onCheckUpdates;
  final Function(int deviceDbId, PendingUpdate update) onTriggerUpdate;

  const _CheckUpdatesDialog({
    required this.devices,
    required this.onCheckUpdates,
    required this.onTriggerUpdate,
  });

  @override
  State<_CheckUpdatesDialog> createState() => _CheckUpdatesDialogState();
}

class _CheckUpdatesDialogState extends State<_CheckUpdatesDialog> {
  PiDevice? _selectedDevice;
  CheckUpdatesResult? _result;
  bool _isChecking = false;
  String? _error;

  List<PiDevice> get _onlineDevices =>
      widget.devices.where((d) => d.isOnline).toList();

  Future<void> _checkUpdates() async {
    if (_selectedDevice == null) return;

    setState(() {
      _isChecking = true;
      _error = null;
      _result = null;
    });

    widget.onCheckUpdates(_selectedDevice!.deviceId);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<OTABloc, OTAState>(
      listener: (context, state) {
        if (state is OTAUpdatesChecked) {
          setState(() {
            _result = state.result;
            _isChecking = false;
          });
        } else if (state is OTAError) {
          setState(() {
            _error = state.message;
            _isChecking = false;
          });
        } else if (state is OTAUpdateTriggered) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.success,
            ),
          );
        }
      },
      child: AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    LucideIcons.refreshCw,
                    color: AppColors.success,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Check for Updates',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'See if any updates are pending',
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
          ],
        ),
        content: SizedBox(
          width: 450,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Device selection
              Text(
                'Select Device',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<PiDevice>(
                value: _selectedDevice,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                hint: Text(
                  'Choose a device',
                  style: GoogleFonts.inter(color: AppColors.textSecondary),
                ),
                items: _onlineDevices.map((device) {
                  return DropdownMenuItem<PiDevice>(
                    value: device,
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          device.deviceId,
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedDevice = value;
                    _result = null;
                    _error = null;
                  });
                },
              ),
              const SizedBox(height: 16),
              // Check button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _selectedDevice != null && !_isChecking
                      ? _checkUpdates
                      : null,
                  icon: _isChecking
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(LucideIcons.search, size: 16),
                  label: Text(
                    _isChecking ? 'Checking...' : 'Check for Updates',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              // Results
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.alertCircle,
                        size: 18,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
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
              if (_result != null) ...[
                const SizedBox(height: 16),
                if (!_result!.updatesAvailable) ...[
                  // No updates available
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.checkCircle,
                            size: 24,
                            color: AppColors.success,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Device is Up to Date',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.success,
                                ),
                              ),
                              Text(
                                'No pending updates for this device',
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
                ] else ...[
                  // Updates available
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.alertTriangle,
                          size: 18,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${_result!.updates.length} update${_result!.updates.length > 1 ? 's' : ''} available',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // List of updates
                  Container(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _result!.updates.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final update = _result!.updates[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.fileCode,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      update.name,
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (update.version != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'v${update.version}',
                                        style: GoogleFonts.inter(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.hardDrive,
                                    size: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    update.formattedSize,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  if (update.targetPath != null) ...[
                                    const SizedBox(width: 12),
                                    Icon(
                                      LucideIcons.folderOpen,
                                      size: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        update.targetPath!,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () => widget.onTriggerUpdate(
                                    _selectedDevice!.id,
                                    update,
                                  ),
                                  icon: Icon(LucideIcons.download, size: 14),
                                  label: Text('Install Now'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Action card widget for header actions
class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool isLoading;
  final VoidCallback? onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.isLoading = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: color,
                        ),
                      )
                    : Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, size: 18, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Info chip for displaying file metadata
class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
