import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:file_picker/file_picker.dart';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';

class EditFleetDialog extends StatefulWidget {
  final String? name;
  final String? phone;
  final String? email;
  final String? logoUrl;
  final Function(Map<String, dynamic>) onSave;

  const EditFleetDialog({
    super.key,
    this.name,
    this.phone,
    this.email,
    this.logoUrl,
    required this.onSave,
  });

  @override
  State<EditFleetDialog> createState() => _EditFleetDialogState();

  static Future<void> show(
    BuildContext context, {
    String? name,
    String? phone,
    String? email,
    String? logoUrl,
    required Function(Map<String, dynamic>) onSave,
  }) {
    return showDialog(
      context: context,
      builder: (context) => EditFleetDialog(
        name: name,
        phone: phone,
        email: email,
        logoUrl: logoUrl,
        onSave: onSave,
      ),
    );
  }
}

class _EditFleetDialogState extends State<EditFleetDialog> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  String? _logoFileName;
  bool _isLoading = false;
  bool _isUploadingImage = false;
  String? _imageUrl;
  Uint8List? _imageBytes;
  String? _imageName;
  final ApiClient _apiClient = sl<ApiClient>();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.name ?? '');
    _phoneController = TextEditingController(text: widget.phone ?? '');
    _emailController = TextEditingController(text: widget.email ?? '');
    _imageUrl = widget.logoUrl;
    _logoFileName = widget.logoUrl != null ? 'Current Logo' : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Editing Fleet Record',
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
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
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
            const SizedBox(height: 24),
            
            // Fleet Name
            _buildTextField(
              controller: _nameController,
              hint: 'Fleet Name',
            ),
            const SizedBox(height: 16),
            
            // Phone Number
            _buildTextField(
              controller: _phoneController,
              hint: 'Phone Number',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),
            
            // Email
            _buildTextField(
              controller: _emailController,
              hint: 'Email Address',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            
            // Logo Upload
            _buildLogoUpload(),
            const SizedBox(height: 24),
            
            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Update Fleet Record',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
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
    TextInputType? keyboardType,
  }) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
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

  Widget _buildLogoUpload() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fleet Logo',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _isUploadingImage ? null : _pickImage,
          child: Container(
            width: double.infinity,
            height: 120,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: _isUploadingImage
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _imageBytes != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          _imageBytes!,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      )
                    : _imageUrl != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              _imageUrl!,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return _buildImagePlaceholder();
                              },
                            ),
                          )
                        : _buildImagePlaceholder(),
          ),
        ),
        if (_imageBytes != null || _imageUrl != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _isUploadingImage ? null : _removeImage,
            icon: const Icon(LucideIcons.trash2, size: 16),
            label: Text(
              'Remove Image',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildImagePlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          LucideIcons.image,
          size: 32,
          color: AppColors.textSecondary.withOpacity(0.5),
        ),
        const SizedBox(height: 8),
        Text(
          'Click to upload fleet logo',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary.withOpacity(0.7),
          ),
        ),
        Text(
          'PNG, JPG up to 5MB',
          style: GoogleFonts.inter(
            fontSize: 10,
            color: AppColors.textSecondary.withOpacity(0.5),
          ),
        ),
      ],
    );
  }

  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.bytes != null) {
          setState(() {
            _imageBytes = file.bytes;
            _imageName = file.name;
            _imageUrl = null;
          });
          await _uploadImage();
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to pick image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _uploadImage() async {
    if (_imageBytes == null) return;

    setState(() => _isUploadingImage = true);

    try {
      final formData = FormData.fromMap({
        'image': MultipartFile.fromBytes(
          _imageBytes!,
          filename: _imageName ?? 'fleet_image.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      });

      final response = await _apiClient.dio.post(
        '/upload/fleet-image',
        data: formData,
      );

      if (response.statusCode == 200) {
        setState(() {
          _imageUrl = response.data['image_url'];
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to upload image: $e'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() {
        _imageBytes = null;
      });
    } finally {
      setState(() => _isUploadingImage = false);
    }
  }

  void _removeImage() {
    setState(() {
      _imageBytes = null;
      _imageName = null;
      _imageUrl = null;
    });
  }

  void _handleSave() {
    if (_nameController.text.isEmpty) {
      return;
    }

    setState(() => _isLoading = true);

    final data = {
      'name': _nameController.text,
      'phone': _phoneController.text,
      'email': _emailController.text,
      'image': _imageUrl,
    };

    widget.onSave(data);
  }
}
