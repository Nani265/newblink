import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../di/injection_container.dart';
import '../services/upload_service.dart';
import '../theme/app_colors.dart';

class ImageUploadWidget extends StatefulWidget {
  final String? initialImageUrl;
  final UploadType uploadType;
  final Function(String imageUrl) onImageUploaded;
  final Function()? onImageDeleted;
  final double height;
  final double width;

  const ImageUploadWidget({
    super.key,
    this.initialImageUrl,
    required this.uploadType,
    required this.onImageUploaded,
    this.onImageDeleted,
    this.height = 150,
    this.width = 150,
  });

  @override
  State<ImageUploadWidget> createState() => _ImageUploadWidgetState();
}

class _ImageUploadWidgetState extends State<ImageUploadWidget> {
  String? _imageUrl;
  Uint8List? _imageBytes;
  bool _isUploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.initialImageUrl;
  }

  Future<void> _pickAndUploadImage() async {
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
            _isUploading = true;
            _error = null;
          });

          final uploadService = sl<UploadService>();
          final uploadResult = await uploadService.uploadImage(
            imageBytes: file.bytes!,
            fileName: file.name,
            type: widget.uploadType,
          );

          uploadResult.fold(
            (failure) {
              setState(() {
                _isUploading = false;
                _error = failure.message;
              });
            },
            (imageUrl) {
              setState(() {
                _imageUrl = imageUrl;
                _isUploading = false;
              });
              widget.onImageUploaded(imageUrl);
            },
          );
        }
      }
    } catch (e) {
      setState(() {
        _isUploading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: _isUploading ? null : _pickAndUploadImage,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: widget.height,
            width: widget.width,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _error != null ? AppColors.error : AppColors.border,
                width: 2,
                style: BorderStyle.solid,
              ),
            ),
            child: _buildContent(),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.error,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildContent() {
    if (_isUploading) {
      // Show local preview while uploading
      if (_imageBytes != null) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                _imageBytes!,
                fit: BoxFit.cover,
              ),
            ),
            const Center(
              child: CircularProgressIndicator(),
            ),
          ],
        );
      }
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    // Show local bytes if available (just uploaded)
    if (_imageBytes != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              _imageBytes!,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(
                    LucideIcons.edit2,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                if (widget.onImageDeleted != null) ...[
                  const SizedBox(width: 4),
                  GestureDetector(
                    onTap: _handleDelete,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    // Show URL image (from initial or after page reload)
    if (_imageUrl != null && _imageUrl!.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              _imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(
                    LucideIcons.edit2,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                if (widget.onImageDeleted != null) ...[
                  const SizedBox(width: 4),
                  GestureDetector(
                    onTap: _handleDelete,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return _buildPlaceholder();
  }

  void _handleDelete() {
    setState(() {
      _imageUrl = null;
      _imageBytes = null;
      _error = null;
    });
    widget.onImageDeleted?.call();
  }

  Widget _buildPlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          widget.uploadType == UploadType.vehicle
              ? LucideIcons.truck
              : LucideIcons.user,
          size: 32,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: 8),
        Text(
          'Click to upload',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
