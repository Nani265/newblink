import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/image_upload_widget.dart';
import '../../data/models/driver_model.dart';

enum DriverDialogMode { add, edit }

class DriverDialog extends StatefulWidget {
  final DriverDialogMode mode;
  final DriverModel? driver;
  final Function(Map<String, dynamic>) onSave;

  const DriverDialog({
    super.key,
    required this.mode,
    this.driver,
    required this.onSave,
  });

  @override
  State<DriverDialog> createState() => _DriverDialogState();
}

class _DriverDialogState extends State<DriverDialog> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _licenceNumberController;
  String? _photoFile;
  String? _licenceImageFile;
  bool _photoDeleted = false;
  bool _licenceImageDeleted = false;
  
  // Face registration
  Uint8List? _faceImageBytes;
  String? _faceImageMimeType;
  bool _registerFaceAfterSave = false;
  bool _isRegisteringFace = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.driver?.name ?? '');
    _phoneController = TextEditingController(text: widget.driver?.phone ?? '');
    _licenceNumberController = TextEditingController(text: widget.driver?.licenceNumber ?? '');
    _photoFile = widget.driver?.image;
    _licenceImageFile = widget.driver?.licenceImage;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _licenceNumberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.mode == DriverDialogMode.edit;

    final screenHeight = MediaQuery.of(context).size.height;
    final maxDialogHeight = screenHeight * 0.85;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        constraints: BoxConstraints(maxHeight: maxDialogHeight),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 32, 32, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEdit ? 'Editing Driver Record' : 'Adding New Driver',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTextField(
                      controller: _nameController,
                      hint: 'Driver Name',
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _phoneController,
                      hint: 'Phone Number',
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _licenceNumberController,
                      hint: 'Licence Number',
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          'Licence Image',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ImageUploadWidget(
                      initialImageUrl: _licenceImageFile,
                      uploadType: UploadType.driver,
                      onImageUploaded: (imageUrl) {
                        setState(() {
                          _licenceImageFile = imageUrl;
                        });
                      },
                      onImageDeleted: () {
                        setState(() {
                          _licenceImageFile = null;
                          _licenceImageDeleted = true;
                        });
                      },
                      height: 120,
                      width: double.infinity,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          'Driver Photo',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ImageUploadWidget(
                      initialImageUrl: _photoFile,
                      uploadType: UploadType.driver,
                      onImageUploaded: (imageUrl) {
                        setState(() {
                          _photoFile = imageUrl;
                        });
                      },
                      onImageDeleted: () {
                        setState(() {
                          _photoFile = null;
                          _photoDeleted = true;
                        });
                      },
                      height: 120,
                      width: double.infinity,
                    ),
                    const SizedBox(height: 24),
                    _buildFaceRegistrationSection(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(32),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _handleSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    isEdit ? 'Update Driver Record' : 'Add Driver',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
  }) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        style: GoogleFonts.inter(
          fontSize: 14,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  void _handleSave() {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter driver name'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    
    if (_phoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter phone number'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final data = {
      'name': _nameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'licence_number': _licenceNumberController.text.trim(),
      'licence_image': _licenceImageFile ?? '',
      'clear_licence_image': _licenceImageDeleted && _licenceImageFile == null,
      'image': _photoFile ?? '',
      'clear_image': _photoDeleted && _photoFile == null,
      'status': 1,
    };

    widget.onSave(data);
    Navigator.of(context).pop();
  }

  Widget _buildFaceRegistrationSection() {
    final isEdit = widget.mode == DriverDialogMode.edit;
    final hasFaceRegistered = widget.driver?.hasFaceRegistered ?? false;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasFaceRegistered
              ? AppColors.success.withValues(alpha: 0.3)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasFaceRegistered ? LucideIcons.userCheck : LucideIcons.scan,
                size: 18,
                color: hasFaceRegistered ? AppColors.success : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                'Face Recognition',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (hasFaceRegistered)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Registered',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.success,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (isEdit && hasFaceRegistered) ...[
            // Show existing face info
            Row(
              children: [
                if (widget.driver?.faceS3Url != null && widget.driver!.faceS3Url!.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      widget.driver!.faceS3Url!,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      },
                      errorBuilder: (_, error, ___) {
                        debugPrint('Face image error: $error, URL: ${widget.driver!.faceS3Url}');
                        return Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(LucideIcons.userCheck, color: AppColors.success, size: 24),
                        );
                      },
                    ),
                  )
                else
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.userCheck, color: AppColors.success, size: 24),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Face registered for driver identification',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isRegisteringFace ? null : _pickFaceImage,
                    icon: const Icon(LucideIcons.refreshCw, size: 14),
                    label: Text('Update', style: GoogleFonts.inter(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isRegisteringFace ? null : _deleteFace,
                    icon: const Icon(LucideIcons.trash2, size: 14),
                    label: Text('Remove', style: GoogleFonts.inter(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            // Show option to register face
            Text(
              isEdit
                  ? 'Register driver\'s face for automatic identification'
                  : 'You can register face after creating the driver',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (isEdit) ...[
              const SizedBox(height: 12),
              if (_faceImageBytes != null) ...[
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        _faceImageBytes!,
                        width: 50,
                        height: 50,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Face image selected',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.success,
                            ),
                          ),
                          Text(
                            'Will be registered when you save',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _faceImageBytes = null;
                          _faceImageMimeType = null;
                          _registerFaceAfterSave = false;
                        });
                      },
                      icon: const Icon(LucideIcons.x, size: 16),
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isRegisteringFace ? null : _pickFaceImage,
                    icon: _isRegisteringFace
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.camera, size: 14),
                    label: Text(
                      _isRegisteringFace ? 'Processing...' : 'Select Face Image',
                      style: GoogleFonts.inter(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _pickFaceImage() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );

    if (image == null) return;

    final bytes = await image.readAsBytes();
    final mimeType = image.mimeType ?? 'image/jpeg';

    setState(() {
      _faceImageBytes = bytes;
      _faceImageMimeType = mimeType;
      _registerFaceAfterSave = true;
    });

    // If editing, register immediately
    if (widget.mode == DriverDialogMode.edit && widget.driver != null) {
      await _registerFaceNow();
    }
  }

  Future<void> _registerFaceNow() async {
    if (_faceImageBytes == null || widget.driver == null) return;

    setState(() => _isRegisteringFace = true);

    try {
      final apiClient = sl<ApiClient>();
      final base64Image = base64Encode(_faceImageBytes!);
      
      // Send base64 encoded image
      final response = await apiClient.post(
        '/drivers/${widget.driver!.id}/register-face',
        data: {
          'image': base64Image,
          'mimeType': _faceImageMimeType ?? 'image/jpeg',
        },
      );

      if (response['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Face registered successfully'),
              backgroundColor: AppColors.success,
            ),
          );
          // Close dialog after successful face registration to refresh driver data
          Navigator.of(context).pop();
        }
      } else {
        throw Exception(response['error'] ?? 'Failed to register face');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to register face: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRegisteringFace = false);
      }
    }
  }

  Future<void> _deleteFace() async {
    if (widget.driver == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Face Registration', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        content: Text(
          'Are you sure you want to delete the face registration?',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isRegisteringFace = true);

    try {
      final apiClient = sl<ApiClient>();
      await apiClient.delete('/drivers/${widget.driver!.id}/face');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Face registration deleted'),
            backgroundColor: AppColors.success,
          ),
        );
        // Close dialog after successful deletion to refresh driver data
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete face: $e'),
            backgroundColor: AppColors.error,
          ),
        );
        setState(() => _isRegisteringFace = false);
      }
    }
  }
}
