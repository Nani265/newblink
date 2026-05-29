import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/websocket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/fullscreen_image_viewer.dart';
import '../../../../core/widgets/live_webrtc_viewer.dart';

enum VehicleApsFeedMode { live, day, week, month }

class VehicleApsFeedCard extends StatefulWidget {
  final int vehicleId;
  final bool useDetailedLayout;

  const VehicleApsFeedCard({super.key, required this.vehicleId, this.useDetailedLayout = false});

  @override
  State<VehicleApsFeedCard> createState() => _VehicleApsFeedCardState();
}

class _VehicleApsFeedCardState extends State<VehicleApsFeedCard> with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  final List<FeedItem> _liveItems = [];
  final List<FeedItem> _historicalItems = [];
  final Map<String, List<FeedItem>> _groupedByDate = {};
  late final WebSocketService _wsService;
  late final ApiClient _apiClient;
  StreamSubscription<VehicleUpdate>? _wsSubscription;
  static const int _maxFeedItems = 50;
  static const int _initialLoadLimit = 10;
  static const int _loadMoreLimit = 10;
  VehicleApsFeedMode _currentMode = VehicleApsFeedMode.month;
  
  // NoFace tracking - only show alert/image after 3 continuous seconds
  Timer? _noFaceTimer;
  DateTime? _noFaceStartTime;
  VehicleUpdate? _pendingNoFaceUpdate;
  static const Duration _noFaceDuration = Duration(seconds: 3);
  bool _isLoadingHistorical = false;
  bool _isLoadingMore = false;
  bool _hasMoreImages = true;
  int _currentPage = 1;
  final ScrollController _thumbnailScrollController = ScrollController();
  final ScrollController _dateSelectorScrollController = ScrollController();
  bool _dateCanScrollLeft = false;
  bool _dateCanScrollRight = false;
  bool _isModeMenuOpen = false;
  String? _selectedDate;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  
  // Date summary for week view - stores dates with their image counts
  final List<Map<String, dynamic>> _dateSummary = [];

  @override
  void initState() {
    super.initState();
    _wsService = sl<WebSocketService>();
    _apiClient = sl<ApiClient>();
    _wsSubscription = _wsService.updates.listen(_onUpdate);
    _dateSelectorScrollController.addListener(_updateDateScrollArrows);

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();
    
    // Load month data by default
    _loadHistoricalImages(VehicleApsFeedMode.month, isInitialLoad: true);
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    _thumbnailScrollController.dispose();
    _dateSelectorScrollController.dispose();
    _fadeController.dispose();
    _noFaceTimer?.cancel();
    super.dispose();
  }

  void _updateDateScrollArrows() {
    if (!_dateSelectorScrollController.hasClients) return;
    final position = _dateSelectorScrollController.position;
    final canLeft = _dateSelectorScrollController.offset > 1;
    final canRight = _dateSelectorScrollController.offset < position.maxScrollExtent - 1;
    if (canLeft != _dateCanScrollLeft || canRight != _dateCanScrollRight) {
      setState(() {
        _dateCanScrollLeft = canLeft;
        _dateCanScrollRight = canRight;
      });
    }
  }

  void _scrollDateSelector({required bool forward}) {
    if (!_dateSelectorScrollController.hasClients) return;
    const step = 160.0;
    final current = _dateSelectorScrollController.offset;
    final target = (forward ? current + step : current - step)
        .clamp(0.0, _dateSelectorScrollController.position.maxScrollExtent);
    _dateSelectorScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _onModeChanged(VehicleApsFeedMode mode) {
    if (_currentMode == mode) return;

    setState(() {
      _currentMode = mode;
      _currentIndex = 0;
      _currentPage = 1;
      _hasMoreImages = true;
    });

    if (mode != VehicleApsFeedMode.live) {
      _loadHistoricalImages(mode, isInitialLoad: true);
    }
  }

  void _openModeMenu() {
    if (_currentMode != VehicleApsFeedMode.live || _isModeMenuOpen) return;
    setState(() {
      _isModeMenuOpen = true;
    });
  }

  void _closeModeMenu() {
    if (!_isModeMenuOpen) return;
    setState(() {
      _isModeMenuOpen = false;
    });
  }

  Future<void> _loadHistoricalImages(VehicleApsFeedMode mode, {bool isInitialLoad = false}) async {
    if (isInitialLoad) {
      setState(() {
        _isLoadingHistorical = true;
        _historicalItems.clear();
        _groupedByDate.clear();
        _dateSummary.clear();
        _selectedDate = null;
        _currentPage = 1;
        _hasMoreImages = true;
      });
    } else {
      setState(() {
        _isLoadingMore = true;
      });
    }

    try {
      final now = DateTime.now();
      String startDate;
      String endDate = DateFormat('yyyy-MM-dd').format(now);

      if (mode == VehicleApsFeedMode.day) {
        startDate = endDate; // Today only
      } else if (mode == VehicleApsFeedMode.week) {
        // Week - last 7 days
        startDate = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 7)));
      } else {
        // Month - last 30 days
        startDate = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 30)));
      }

      // For week/month view, first load date summary to show all available dates
      if ((mode == VehicleApsFeedMode.week || mode == VehicleApsFeedMode.month) && isInitialLoad) {
        await _loadDateSummary(startDate, endDate);
        // After loading summary, load images for the first (most recent) date
        if (_dateSummary.isNotEmpty) {
          _selectedDate = _dateSummary.first['date'];
          await _loadImagesForDate(_selectedDate!);
        }
        return;
      }

      // For day view or loading more images
      final limit = isInitialLoad ? _initialLoadLimit : _loadMoreLimit;
      final response = await _apiClient.get(
        '/vehicle-images/${widget.vehicleId}',
        queryParameters: {
          'start_date': startDate,
          'end_date': endDate,
          'limit': '$limit',
          'page': '$_currentPage',
        },
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> images = response['data'];
        final List<FeedItem> items = _parseImages(images);
        
        setState(() {
          _historicalItems.addAll(items);
          _hasMoreImages = images.length >= limit;
          _currentPage++;
        });
      }
    } catch (e) {
      debugPrint('Error loading historical images: $e');
    } finally {
      setState(() {
        _isLoadingHistorical = false;
        _isLoadingMore = false;
      });
      if (isInitialLoad) {
        _fadeController.reset();
        _fadeController.forward();
      }
    }
  }

  /// Load date summary for week view - shows all dates with image counts
  Future<void> _loadDateSummary(String startDate, String endDate) async {
    try {
      final response = await _apiClient.get(
        '/vehicle-images/${widget.vehicleId}/date-summary',
        queryParameters: {
          'start_date': startDate,
          'end_date': endDate,
        },
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> dates = response['data'];
        setState(() {
          _dateSummary.clear();
          for (final d in dates) {
            _dateSummary.add({
              'date': d['date']?.toString().split('T').first ?? '',
              'count': d['count'] ?? 0,
            });
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading date summary: $e');
    }
  }

  /// Load images for a specific date (used in week view)
  Future<void> _loadImagesForDate(String date, {bool loadMore = false}) async {
    if (!loadMore) {
      setState(() {
        _isLoadingHistorical = true;
        _historicalItems.clear();
        _currentPage = 1;
        _hasMoreImages = true;
      });
    } else {
      setState(() {
        _isLoadingMore = true;
      });
    }

    try {
      final limit = loadMore ? _loadMoreLimit : _initialLoadLimit;
      final response = await _apiClient.get(
        '/vehicle-images/${widget.vehicleId}',
        queryParameters: {
          'start_date': date,
          'end_date': date,
          'limit': '$limit',
          'page': '$_currentPage',
        },
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> images = response['data'];
        final List<FeedItem> items = _parseImages(images);
        
        setState(() {
          _historicalItems.addAll(items);
          _hasMoreImages = images.length >= limit;
          _currentPage++;
        });
      }
    } catch (e) {
      debugPrint('Error loading images for date: $e');
    } finally {
      setState(() {
        _isLoadingHistorical = false;
        _isLoadingMore = false;
      });
      if (!loadMore) {
        _fadeController.reset();
        _fadeController.forward();
      }
    }
  }

  List<FeedItem> _parseImages(List<dynamic> images) {
    final List<FeedItem> items = [];
    for (final img in images) {
      final item = FeedItem(
        imageUrl: img['image_url'],
        thumbnailUrl: img['thumbnail_url'],
        time: _formatTime(img['captured_at']),
        speed: '${_parseSpeed(img['speed'])}Km/h',
        event: img['driver_status'] ?? 'Unknown',
        dateTime: _formatDateTime(img['captured_at']),
        currentSpeed: '${_parseSpeed(img['speed'])} Km/h',
        vehicleName: img['vehicle_name'],
        plateNumber: img['plate_number'],
        capturedAt: img['captured_at'],
        isGIF: img['is_gif'] ?? false,
        frameCount: img['frame_count'] ?? 0,
        vehicleId: img['vehicle_id'] ?? widget.vehicleId,
        latitude: (img['latitude'] as num?)?.toDouble(),
        longitude: (img['longitude'] as num?)?.toDouble(),
      );
      items.add(item);
    }
    return items;
  }

  Future<void> _loadMoreImages() async {
    if (_isLoadingMore || !_hasMoreImages) return;
    
    // For week view, load more for the selected date
    if (_currentMode == VehicleApsFeedMode.week && _selectedDate != null) {
      await _loadImagesForDate(_selectedDate!, loadMore: true);
    } else {
      await _loadHistoricalImages(_currentMode, isInitialLoad: false);
    }
  }

  /// Load more images and return the new items (for fullscreen viewer)
  Future<List<FeedItem>> _loadMoreAndReturnItems() async {
    if (_isLoadingMore || !_hasMoreImages) return [];
    
    final previousCount = _historicalItems.length;
    
    // For week view, load more for the selected date
    if (_currentMode == VehicleApsFeedMode.week && _selectedDate != null) {
      await _loadImagesForDate(_selectedDate!, loadMore: true);
    } else {
      await _loadHistoricalImages(_currentMode, isInitialLoad: false);
    }
    
    // Return only the newly added items
    if (_historicalItems.length > previousCount) {
      return _historicalItems.sublist(previousCount);
    }
    return [];
  }
  
  String _extractDateKey(String? timestamp) {
    if (timestamp == null) return DateFormat('yyyy-MM-dd').format(DateTime.now());
    try {
      final dt = DateTime.parse(timestamp);
      return DateFormat('yyyy-MM-dd').format(dt);
    } catch (e) {
      return DateFormat('yyyy-MM-dd').format(DateTime.now());
    }
  }
  
  String _formatDateLabel(String dateKey) {
    try {
      final dt = DateTime.parse(dateKey);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dateOnly = DateTime(dt.year, dt.month, dt.day);
      
      if (dateOnly == today) return 'Today';
      if (dateOnly == yesterday) return 'Yesterday';
      return DateFormat('MMM d').format(dt);
    } catch (e) {
      return dateKey;
    }
  }

  String _parseSpeed(dynamic speed) {
    if (speed == null) return '0';
    if (speed is num) return speed.toStringAsFixed(0);
    return speed.toString();
  }

  String _formatTime(String? timestamp) {
    if (timestamp == null) return '';
    return AppDateUtils.parseAndFormatTime(timestamp);
  }

  String _formatDateTime(String? timestamp) {
    if (timestamp == null) return '';
    return AppDateUtils.parseAndFormat(timestamp);
  }

  void _onUpdate(VehicleUpdate update) {
    if (update.type != 'image') return;
    if (update.imageUrl == null || update.imageUrl!.isEmpty) return;
    if (update.driverStatus == 'Active') return;

    // Filter by vehicle ID - only show updates for this specific vehicle
    if (update.vehicleId != widget.vehicleId) return;

    // Special handling for NoFace: only show after 3 continuous seconds
    if (update.driverStatus == 'NoFace') {
      _handleNoFaceUpdate(update);
      return;
    }

    // For non-NoFace status, reset the noface tracking
    _resetNoFaceTracking();

    // Process the update immediately for other statuses
    _addFeedItem(update);
  }

  /// Handle NoFace updates - only show alert/image after 3 continuous seconds
  void _handleNoFaceUpdate(VehicleUpdate update) {
    final now = DateTime.now();

    if (_noFaceStartTime == null) {
      // First NoFace detection - start tracking
      _noFaceStartTime = now;
      _pendingNoFaceUpdate = update;
      
      // Start a timer to check after 3 seconds
      _noFaceTimer?.cancel();
      _noFaceTimer = Timer(_noFaceDuration, () {
        // Timer fired - check if we still have a pending noface update
        if (_pendingNoFaceUpdate != null && _noFaceStartTime != null) {
          // 3 seconds of continuous noface - show the alert/image
          _addFeedItem(_pendingNoFaceUpdate!);
          _resetNoFaceTracking();
        }
      });
    } else {
      // Continuing NoFace detection - update the pending update with latest data
      _pendingNoFaceUpdate = update;
      
      // Check if 3 seconds have passed since first detection
      final elapsed = now.difference(_noFaceStartTime!);
      if (elapsed >= _noFaceDuration) {
        // 3 seconds reached - show the alert/image
        _noFaceTimer?.cancel();
        _addFeedItem(update);
        _resetNoFaceTracking();
      }
    }
  }

  /// Reset NoFace tracking state
  void _resetNoFaceTracking() {
    _noFaceTimer?.cancel();
    _noFaceTimer = null;
    _noFaceStartTime = null;
    _pendingNoFaceUpdate = null;
  }

  /// Add a feed item from a vehicle update
  void _addFeedItem(VehicleUpdate update) {
    final eventName = _getEventName(update.driverStatus);
    final istTime = AppDateUtils.toIST(update.timestamp);

    setState(() {
      _liveItems.insert(
        0,
        FeedItem(
          imageUrl: update.imageUrl,
          thumbnailUrl: update.thumbnailUrl,
          time: DateFormat('HH:mm:ss').format(istTime),
          speed: '${update.speed.toStringAsFixed(0)}Km/h',
          event: eventName,
          dateTime: DateFormat('yyyy-MM-dd HH:mm:ss').format(istTime),
          currentSpeed: '${update.speed.toStringAsFixed(0)} Km/h',
          vehicleName: update.vehicleName,
          plateNumber: update.plateNumber,
          isGIF: update.isGIF,
          frameCount: update.frameCount,
          vehicleId: update.vehicleId,
          latitude: update.latitude,
          longitude: update.longitude,
        ),
      );

      if (_liveItems.length > _maxFeedItems) {
        _liveItems.removeLast();
      }

      _currentIndex = 0;
    });
  }

  String _getEventName(String status) {
    switch (status) {
      case 'Sleeping':
        return 'Drowsy/Sleeping';
      case 'Yawning':
        return 'Fatigue';
      case 'NoFace':
        return 'No Face';
      case 'OverSpeeding':
        return 'Overspeed';
      case 'ExtremeOverSpeeding':
        return 'Extreme Overspeed';
      case 'RashDriving':
        return 'Rash Driving';
      default:
        return status;
    }
  }

  List<FeedItem> get _displayItems {
    if (_currentMode == VehicleApsFeedMode.live) {
      return _liveItems;
    }
    // For both day and week view, use _historicalItems
    return _historicalItems;
  }

  void _openFullscreenViewer() {
    if (_displayItems.isEmpty) return;
    
    FullscreenImageViewer.show(
      context,
      items: _displayItems,
      initialIndex: _currentIndex,
      onLoadMore: _currentMode != VehicleApsFeedMode.live ? _loadMoreAndReturnItems : null,
      hasMore: _currentMode != VehicleApsFeedMode.live && _hasMoreImages,
      useDetailedLayout: widget.useDetailedLayout,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 420,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'APS Feed',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (_displayItems.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_displayItems.length}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              _buildModeSelector(),
            ],
          ),
          // Date selector for week/month view
          if ((_currentMode == VehicleApsFeedMode.week || _currentMode == VehicleApsFeedMode.month) && _dateSummary.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildDateSelector(),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: KeyedSubtree(
              key: ValueKey('vehicle-${widget.vehicleId}-${_currentMode.name}'),
              child: _currentMode == VehicleApsFeedMode.live
                  ? _isModeMenuOpen
                      ? _buildLiveMenuShield()
                      : LiveWebRtcViewer(roomId: 'vehicle-${widget.vehicleId}')
                  : _isLoadingHistorical
                      ? _buildLoadingState()
                      : _displayItems.isEmpty
                          ? _buildEmptyState()
                          : FadeTransition(
                              opacity: _fadeAnimation,
                              child: _buildFeedContent(),
                            ),
            ),
          ),
          if (_displayItems.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildThumbnailStrip(),
          ],
        ],
      ),
    );
  }
  
  Widget _buildDateSelector() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateDateScrollArrows());

    return SizedBox(
      height: 32,
      child: Row(
        children: [
          _buildDateNavButton(isLeft: true, enabled: _dateCanScrollLeft),
          const SizedBox(width: 6),
          Expanded(
            child: ListView.builder(
              controller: _dateSelectorScrollController,
              scrollDirection: Axis.horizontal,
              itemCount: _dateSummary.length,
              itemBuilder: (context, index) {
                final dateData = _dateSummary[index];
                final dateKey = dateData['date'] as String;
                final isSelected = dateKey == _selectedDate;
                final count = dateData['count'] as int;

                return GestureDetector(
                  onTap: () {
                    if (_selectedDate != dateKey) {
                      setState(() {
                        _selectedDate = dateKey;
                        _currentIndex = 0;
                      });
                      _loadImagesForDate(dateKey);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primary : AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? AppColors.primary : AppColors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatDateLabel(dateKey),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isSelected ? Colors.white : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.2)
                                : AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$count',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? Colors.white : AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 6),
          _buildDateNavButton(isLeft: false, enabled: _dateCanScrollRight),
        ],
      ),
    );
  }

  Widget _buildDateNavButton({required bool isLeft, required bool enabled}) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled ? 1.0 : 0.0,
      child: IgnorePointer(
        ignoring: !enabled,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => _scrollDateSelector(forward: !isLeft),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              alignment: Alignment.center,
              child: Icon(
                isLeft ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnailStrip() {
    final items = _displayItems;
    if (items.isEmpty) return const SizedBox.shrink();
    
    // Add loading indicator at the end if loading more
    final showLoadingIndicator = _currentMode != VehicleApsFeedMode.live && _hasMoreImages;
    final itemCount = items.length + (showLoadingIndicator ? 1 : 0);
    
    return SizedBox(
      height: 48,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          // Load more when scrolled near the end
          if (notification is ScrollEndNotification &&
              _currentMode != VehicleApsFeedMode.live &&
              _hasMoreImages &&
              !_isLoadingMore) {
            final maxScroll = notification.metrics.maxScrollExtent;
            final currentScroll = notification.metrics.pixels;
            // Load more when within 100 pixels of the end
            if (maxScroll - currentScroll <= 100) {
              _loadMoreImages();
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
            itemCount: itemCount,
          itemBuilder: (context, index) {
            // Show loading indicator at the end
            if (index >= items.length) {
              return GestureDetector(
                onTap: _isLoadingMore ? null : _loadMoreImages,
                child: MouseRegion(
                  cursor: _isLoadingMore ? SystemMouseCursors.wait : SystemMouseCursors.click,
                  child: Container(
                    width: 48,
                    height: 48,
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
            
            final item = items[index];
            final isSelected = index == _currentIndex;
          
          return GestureDetector(
            onTap: () {
              setState(() {
                _currentIndex = index;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 48,
              height: 48,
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
                    // Use thumbnailUrl (static) for thumbnails, fallback to imageUrl
                    // This prevents GIFs from auto-playing in the thumbnail strip
                    if ((item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty) ||
                        (item.imageUrl != null && item.imageUrl!.isNotEmpty))
                      Image.network(
                        item.thumbnailUrl ?? item.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: AppColors.background,
                          child: const Icon(LucideIcons.image, size: 16, color: AppColors.textSecondary),
                        ),
                      )
                    else
                      Container(
                        color: AppColors.background,
                        child: const Icon(LucideIcons.image, size: 16, color: AppColors.textSecondary),
                      ),
                    // GIF indicator badge for thumbnails
                    if (item.isAnimated)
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
                    Positioned(
                      bottom: 2,
                      right: 2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _getEventColor(item.event),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1),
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
  
  Color _getEventColor(String event) {
    switch (event) {
      case 'Drowsy/Sleeping':
      case 'Sleeping':
        return AppColors.error;
      case 'Fatigue':
      case 'Yawning':
        return const Color(0xFFFF9F43);
      case 'No Face':
      case 'NoFace':
        return const Color(0xFFFF9F43);
      case 'Overspeed':
      case 'OverSpeeding':
        return const Color(0xFFFF9F43);
      case 'Extreme Overspeed':
      case 'ExtremeOverSpeeding':
        return AppColors.error;
      case 'Rash Driving':
      case 'RashDriving':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: PopupMenuButton<VehicleApsFeedMode>(
        initialValue: _currentMode,
        onOpened: _openModeMenu,
        onCanceled: _closeModeMenu,
        onSelected: (mode) {
          _closeModeMenu();
          _onModeChanged(mode);
        },
        itemBuilder: (context) {
          return VehicleApsFeedMode.values.map((mode) {
            return PopupMenuItem<VehicleApsFeedMode>(
              value: mode,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mode == VehicleApsFeedMode.live) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(_getModeLabel(mode)),
                ],
              ),
            );
          }).toList();
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_currentMode == VehicleApsFeedMode.live) ...[
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              _getModeLabel(_currentMode),
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  String _getModeLabel(VehicleApsFeedMode mode) {
    switch (mode) {
      case VehicleApsFeedMode.live:
        return 'Live';
      case VehicleApsFeedMode.day:
        return 'Today';
      case VehicleApsFeedMode.week:
        return 'This Week';
      case VehicleApsFeedMode.month:
        return 'This Month';
    }
  }

  Widget _buildLoadingState() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.background,
      ),
      child: const Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _buildLiveMenuShield() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.black,
      ),
      child: Center(
        child: Text(
          'Select filter',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    String title;
    String subtitle;

    switch (_currentMode) {
      case VehicleApsFeedMode.live:
        title = 'No events yet';
        subtitle = 'Events will appear here in real-time';
        break;
      case VehicleApsFeedMode.day:
        title = 'No images today';
        subtitle = 'No event images captured today for this vehicle';
        break;
      case VehicleApsFeedMode.week:
        title = 'No images this week';
        subtitle = 'No event images captured in the last 7 days';
        break;
      case VehicleApsFeedMode.month:
        title = 'No images this month';
        subtitle = 'No event images captured in the last 30 days';
        break;
    }

    return Container(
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
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.video,
              size: 48,
              color: Colors.white.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.white54,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedContent() {
    final items = _displayItems;
    if (_currentIndex >= items.length) {
      _currentIndex = 0;
    }
    final item = items[_currentIndex];

    return GestureDetector(
      onTap: _openFullscreenViewer,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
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
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
                  ),
                )
              else
                _buildPlaceholder(),
              // Click hint overlay
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.mousePointerClick,
                        size: 12,
                        color: Colors.white70,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Click to expand',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Center(
      child: Icon(
        LucideIcons.video,
        size: 48,
        color: Colors.white.withValues(alpha: 0.5),
      ),
    );
  }
}
