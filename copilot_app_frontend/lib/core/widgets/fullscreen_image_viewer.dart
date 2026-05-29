import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';

/// Data model for feed items displayed in the viewer
class FeedItem {
  final String? imageUrl;
  final String? thumbnailUrl;
  final String time;
  final String speed;
  final String event;
  final String dateTime;
  final String currentSpeed;
  final String? vehicleName;
  final String? plateNumber;
  final String? capturedAt; // Raw timestamp for grouping
  final bool isGIF;
  final int frameCount;
  final String? eventId;
  final int? vehicleId;
  final double? latitude;
  final double? longitude;

  const FeedItem({
    this.imageUrl,
    this.thumbnailUrl,
    required this.time,
    required this.speed,
    required this.event,
    required this.dateTime,
    required this.currentSpeed,
    this.vehicleName,
    this.plateNumber,
    this.capturedAt,
    this.isGIF = false,
    this.frameCount = 0,
    this.eventId,
    this.vehicleId,
    this.latitude,
    this.longitude,
  });

  /// Check if the imageUrl points to a GIF file
  bool get isAnimated => isGIF || (imageUrl?.toLowerCase().endsWith('.gif') ?? false);
}

/// Fullscreen image viewer with keyboard and button navigation
class FullscreenImageViewer extends StatefulWidget {
  final List<FeedItem> items;
  final int initialIndex;
  /// Callback to load more items. Returns the new items to append.
  final Future<List<FeedItem>> Function()? onLoadMore;
  final bool hasMore;
  /// If true, uses the new layout with details panel and View APS button (for Dashboard)
  /// If false, uses the classic fullscreen image layout (for Vehicle Detail page)
  final bool useDetailedLayout;

  const FullscreenImageViewer({
    super.key,
    required this.items,
    this.initialIndex = 0,
    this.onLoadMore,
    this.hasMore = false,
    this.useDetailedLayout = true,
  });

  /// Show the fullscreen viewer as a dialog
  static Future<void> show(
    BuildContext context, {
    required List<FeedItem> items,
    int initialIndex = 0,
    Future<List<FeedItem>> Function()? onLoadMore,
    bool hasMore = false,
    bool useDetailedLayout = true,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => FullscreenImageViewer(
        items: items,
        initialIndex: initialIndex,
        onLoadMore: onLoadMore,
        hasMore: hasMore,
        useDetailedLayout: useDetailedLayout,
      ),
    );
  }

  @override
  State<FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<FullscreenImageViewer> {
  late int _currentIndex;
  late FocusNode _focusNode;
  final ScrollController _thumbnailScrollController = ScrollController();
  late List<FeedItem> _items;
  late bool _hasMore;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _focusNode = FocusNode();
    _items = List.from(widget.items);
    _hasMore = widget.hasMore;
    // Request focus for keyboard events
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore || widget.onLoadMore == null) return;
    
    setState(() {
      _isLoadingMore = true;
    });
    
    try {
      final newItems = await widget.onLoadMore!();
      setState(() {
        if (newItems.isNotEmpty) {
          _items.addAll(newItems);
        }
        _hasMore = newItems.isNotEmpty;
      });
    } catch (e) {
      debugPrint('Error loading more items: $e');
    } finally {
      setState(() {
        _isLoadingMore = false;
      });
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _thumbnailScrollController.dispose();
    super.dispose();
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
    }
  }

  void _goToNext() {
    if (_currentIndex < _items.length - 1) {
      setState(() {
        _currentIndex++;
      });
    }
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        _goToPrevious();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
        _goToNext();
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _items[_currentIndex];
    
    // Use classic layout for vehicle detail page
    if (!widget.useDetailedLayout) {
      return _buildClassicLayout(item);
    }
    
    // Use new detailed layout for dashboard
    final screenWidth = MediaQuery.of(context).size.width;
    final isWideScreen = screenWidth > 900;

    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Container(
          constraints: BoxConstraints(
            maxWidth: isWideScreen ? 1500 : MediaQuery.of(context).size.width * 0.9,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              // Header with title and close button
              _buildHeader(),
              // Main content - Image and Details side by side
              Expanded(
                child: isWideScreen
                    ? _buildWideLayout(item)
                    : _buildNarrowLayout(item),
              ),
              // Thumbnail strip at bottom
              _buildThumbnailStrip(),
            ],
          ),
        ),
      ),
    );
  }
  
  /// Classic fullscreen layout (for Vehicle Detail page)
  Widget _buildClassicLayout(FeedItem item) {
    final canGoPrevious = _currentIndex > 0;
    final canGoNext = _currentIndex < _items.length - 1;

    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.9,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              // Header with close button
              _buildClassicHeader(),
              // Main content
              Expanded(
                child: Stack(
                  children: [
                    // Image/Content area
                    _buildClassicImageContent(item),
                    // Left navigation button
                    if (canGoPrevious)
                      Positioned(
                        left: 16,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _buildNavButton(
                            icon: LucideIcons.chevronLeft,
                            onTap: _goToPrevious,
                          ),
                        ),
                      ),
                    // Right navigation button
                    if (canGoNext)
                      Positioned(
                        right: 16,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _buildNavButton(
                            icon: LucideIcons.chevronRight,
                            onTap: _goToNext,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // Bottom info and thumbnails
              _buildClassicBottomSection(item),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildClassicHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.8),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'APS Feed - ${_currentIndex + 1} of ${_items.length}',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          Row(
            children: [
              // Keyboard hint
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.keyboard,
                      size: 14,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '← →',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Close button
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  LucideIcons.x,
                  color: Colors.white,
                  size: 24,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClassicImageContent(FeedItem item) {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.purple.shade900,
            Colors.purple.shade800,
          ],
        ),
      ),
      child: Stack(
        children: [
          // Image or placeholder
          if (item.imageUrl != null && item.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                item.imageUrl!,
                fit: BoxFit.contain,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                              loadingProgress.expectedTotalBytes!
                          : null,
                      color: Colors.white,
                    ),
                  );
                },
              ),
            )
          else
            _buildPlaceholder(),
          // Speed overlay
          Positioned(
            top: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                item.currentSpeed,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          // GIF indicator badge
          if (item.isAnimated)
            Positioned(
              top: 16,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.film,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.frameCount > 0 ? 'GIF (${item.frameCount} frames)' : 'GIF',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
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

  Widget _buildClassicBottomSection(FeedItem item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.8),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
      ),
      child: Column(
        children: [
          // Event info
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildClassicInfoRow('Time', item.time),
                      const SizedBox(height: 4),
                      _buildClassicInfoRow('Speed', item.speed),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildClassicInfoRow('Event', item.event),
                      const SizedBox(height: 4),
                      Text(
                        item.dateTime,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Thumbnails
          _buildClassicThumbnails(),
        ],
      ),
    );
  }

  Widget _buildClassicInfoRow(String label, String value) {
    return Row(
      children: [
        Text(
          '$label : ',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildClassicThumbnails() {
    return SizedBox(
      height: 50,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollEndNotification &&
              _hasMore &&
              widget.onLoadMore != null &&
              !_isLoadingMore) {
            final maxScroll = notification.metrics.maxScrollExtent;
            final currentScroll = notification.metrics.pixels;
            if (maxScroll - currentScroll <= 100) {
              _loadMore();
            }
          }
          return false;
        },
        child: Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              _thumbnailScrollController.jumpTo(
                (_thumbnailScrollController.offset + event.scrollDelta.dy).clamp(
                  0.0,
                  _thumbnailScrollController.position.maxScrollExtent,
                ),
              );
            }
          },
          child: ListView.builder(
            controller: _thumbnailScrollController,
            scrollDirection: Axis.horizontal,
            itemCount: _items.length + (_hasMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= _items.length) {
                return GestureDetector(
                  onTap: _isLoadingMore ? null : _loadMore,
                  child: MouseRegion(
                    cursor: _isLoadingMore ? SystemMouseCursors.wait : SystemMouseCursors.click,
                    child: Container(
                      width: 50,
                      height: 50,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: _isLoadingMore
                          ? const Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              ),
                            )
                          : const Center(
                              child: Icon(LucideIcons.moreHorizontal, size: 16, color: Colors.white60),
                            ),
                    ),
                  ),
                );
              }

              final thumbItem = _items[index];
              final isSelected = index == _currentIndex;
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                child: Container(
                  width: 50,
                  height: 50,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if ((thumbItem.thumbnailUrl != null && thumbItem.thumbnailUrl!.isNotEmpty) ||
                            (thumbItem.imageUrl != null && thumbItem.imageUrl!.isNotEmpty))
                          Image.network(
                            thumbItem.thumbnailUrl ?? thumbItem.imageUrl!,
                            fit: BoxFit.cover,
                            width: 50,
                            height: 50,
                            errorBuilder: (_, __, ___) => Container(
                              color: isSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.1),
                              child: Icon(
                                LucideIcons.video,
                                size: 20,
                                color: isSelected ? Colors.white : Colors.white60,
                              ),
                            ),
                          )
                        else
                          Container(
                            color: isSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.1),
                            child: Icon(
                              LucideIcons.video,
                              size: 20,
                              color: isSelected ? Colors.white : Colors.white60,
                            ),
                          ),
                        if (thumbItem.isAnimated)
                          Positioned(
                            top: 2,
                            left: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                'GIF',
                                style: GoogleFonts.inter(
                                  fontSize: 7,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout(FeedItem item) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left side - Image
          Expanded(
            child: _buildImageSection(item),
          ),
          const SizedBox(width: 24),
          // Right side - Details panel
          SizedBox(
            width: 320,
            child: _buildDetailsPanel(item),
          ),
        ],
      ),
    );
  }

  Widget _buildNarrowLayout(FeedItem item) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Image section
          AspectRatio(
            aspectRatio: 4 / 3,
            child: _buildImageSection(item),
          ),
          const SizedBox(height: 16),
          // Details panel
          _buildDetailsPanel(item),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.5)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'APS Feed - ${_currentIndex + 1} of ${_items.length}',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          // Close button
          Material(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: () => Navigator.of(context).pop(),
              borderRadius: BorderRadius.circular(20),
              child: const SizedBox(
                width: 32,
                height: 32,
                child: Icon(
                  LucideIcons.x,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSection(FeedItem item) {
    final canGoPrevious = _currentIndex > 0;
    final canGoNext = _currentIndex < _items.length - 1;

    return Stack(
      children: [
        // Image container
        Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                ? Image.network(
                    item.imageUrl!,
                    fit: BoxFit.contain,
                    alignment: Alignment.center,
                    errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          color: Colors.white,
                        ),
                      );
                    },
                  )
                : _buildPlaceholder(),
          ),
        ),
        // Navigation buttons
        if (canGoPrevious)
          Positioned(
            left: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: _buildNavButton(
                icon: LucideIcons.chevronLeft,
                onTap: _goToPrevious,
              ),
            ),
          ),
        if (canGoNext)
          Positioned(
            right: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: _buildNavButton(
                icon: LucideIcons.chevronRight,
                onTap: _goToNext,
              ),
            ),
          ),
        // GIF indicator badge
        // if (item.isAnimated)
        //   Positioned(
        //     top: 12,
        //     left: 12,
        //     child: Container(
        //       padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        //       decoration: BoxDecoration(
        //         color: AppColors.primary.withValues(alpha: 0.9),
        //         borderRadius: BorderRadius.circular(4),
        //       ),
        //       child: Text(
        //         item.frameCount > 0 ? 'GIF (${item.frameCount} frames)' : 'GIF',
        //         style: GoogleFonts.inter(
        //           fontSize: 10,
        //           fontWeight: FontWeight.w600,
        //           color: Colors.white,
        //         ),
        //       ),
        //     ),
        //   ),
      ],
    );
  }

  Widget _buildDetailsPanel(FeedItem item) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Vehicle Number and Vehicle ID row
          Row(
            children: [
              Expanded(
                child: _buildDetailItem(
                  'Vehicle Number',
                  item.plateNumber ?? '-',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildDetailItem(
                  'Vehicle ID',
                  item.vehicleId?.toString() ?? '-',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Time and Event row
          Row(
            children: [
              Expanded(
                child: _buildDetailItem(
                  'Time',
                  item.dateTime,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildDetailItem(
                  'Event',
                  item.event,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Speed and Latitude/Longitude row
          Row(
            children: [
              Expanded(
                child: _buildDetailItem(
                  'Speed',
                  item.currentSpeed,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildDetailItem(
                  'Latitude Longitude',
                  _formatLatLong(item.latitude, item.longitude),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // View APS button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: item.vehicleId != null
                  ? () => _navigateToApsStats(item.vehicleId!)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
              ),
              child: Text(
                'View APS',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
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
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  String _formatLatLong(double? lat, double? lng) {
    if (lat == null || lng == null) return '-';
    return '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(5)}';
  }

  void _navigateToApsStats(int vehicleId) {
    Navigator.of(context).pop();
    context.go('/aps-stats?vehicle_id=$vehicleId');
  }

  Widget _buildPlaceholder() {
    return Center(
      child: Icon(
        LucideIcons.video,
        size: 80,
        color: Colors.white.withValues(alpha: 0.5),
      ),
    );
  }

  Widget _buildNavButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            icon,
            color: Colors.white,
            size: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnailStrip() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.5)),
        ),
      ),
      child: SizedBox(
        height: 56,
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollEndNotification &&
                _hasMore &&
                widget.onLoadMore != null &&
                !_isLoadingMore) {
              final maxScroll = notification.metrics.maxScrollExtent;
              final currentScroll = notification.metrics.pixels;
              if (maxScroll - currentScroll <= 100) {
                _loadMore();
              }
            }
            return false;
          },
          child: Listener(
            onPointerSignal: (event) {
              if (event is PointerScrollEvent) {
                _thumbnailScrollController.jumpTo(
                  (_thumbnailScrollController.offset + event.scrollDelta.dy).clamp(
                    0.0,
                    _thumbnailScrollController.position.maxScrollExtent,
                  ),
                );
              }
            },
            child: ListView.builder(
              controller: _thumbnailScrollController,
              scrollDirection: Axis.horizontal,
              itemCount: _items.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _items.length) {
                  return GestureDetector(
                    onTap: _isLoadingMore ? null : _loadMore,
                    child: MouseRegion(
                      cursor: _isLoadingMore ? SystemMouseCursors.wait : SystemMouseCursors.click,
                      child: Container(
                        width: 56,
                        height: 56,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: _isLoadingMore
                            ? const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            : const Center(
                                child: Icon(LucideIcons.moreHorizontal, size: 16, color: AppColors.textSecondary),
                              ),
                      ),
                    ),
                  );
                }

                final thumbItem = _items[index];
                final isSelected = index == _currentIndex;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _currentIndex = index;
                    });
                  },
                  child: Container(
                    width: 56,
                    height: 56,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? AppColors.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if ((thumbItem.thumbnailUrl != null && thumbItem.thumbnailUrl!.isNotEmpty) ||
                              (thumbItem.imageUrl != null && thumbItem.imageUrl!.isNotEmpty))
                            Image.network(
                              thumbItem.thumbnailUrl ?? thumbItem.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: isSelected ? AppColors.primary.withValues(alpha: 0.2) : AppColors.background,
                                child: Icon(
                                  LucideIcons.video,
                                  size: 20,
                                  color: isSelected ? AppColors.primary : AppColors.textSecondary,
                                ),
                              ),
                            )
                          else
                            Container(
                              color: isSelected ? AppColors.primary.withValues(alpha: 0.2) : AppColors.background,
                              child: Icon(
                                LucideIcons.video,
                                size: 20,
                                color: isSelected ? AppColors.primary : AppColors.textSecondary,
                              ),
                            ),
                          if (thumbItem.isAnimated)
                            Positioned(
                              top: 2,
                              left: 2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  'GIF',
                                  style: GoogleFonts.inter(
                                    fontSize: 7,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
