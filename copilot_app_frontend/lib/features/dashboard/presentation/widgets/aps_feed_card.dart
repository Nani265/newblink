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

enum ApsFeedMode { live, day, week, month }

class ApsFeedCard extends StatefulWidget {
  final int? ownerId;
  
  const ApsFeedCard({super.key, this.ownerId});

  @override
  State<ApsFeedCard> createState() => _ApsFeedCardState();
}

class _ApsFeedCardState extends State<ApsFeedCard> with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  final List<FeedItem> _feedItems = [];
  final List<FeedItem> _historicalItems = [];
  final List<Map<String, dynamic>> _dateSummary = []; // Date summary for week view
  late final WebSocketService _wsService;
  late final ApiClient _apiClient;
  StreamSubscription<VehicleUpdate>? _wsSubscription;
  static const int _maxFeedItems = 50;
  static const int _initialLoadLimit = 50;
  static const int _loadMoreLimit = 50;
  ApsFeedMode _currentMode = ApsFeedMode.month;
  bool _isLoadingHistorical = false;
  bool _isLoadingMore = false;
  bool _hasMoreImages = true;
  int _currentPage = 1;
  final ScrollController _thumbnailScrollController = ScrollController();
  final ScrollController _dateSelectorScrollController = ScrollController();
  bool _dateCanScrollLeft = false;
  bool _dateCanScrollRight = false;
  bool _isModeMenuOpen = false;
  String? _selectedDate; // For week view date selection
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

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
    _loadDateSummary();
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    _thumbnailScrollController.dispose();
    _dateSelectorScrollController.dispose();
    _fadeController.dispose();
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

  void _onModeChanged(ApsFeedMode mode) {
    if (_currentMode == mode) return;
    
    setState(() {
      _currentMode = mode;
      _currentIndex = 0;
    });

    if (mode == ApsFeedMode.day) {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      setState(() {
        _selectedDate = today;
      });
      _loadImagesForDate(today);
    } else if (mode == ApsFeedMode.week || mode == ApsFeedMode.month) {
      _loadDateSummary();
    }
  }

  void _openModeMenu() {
    if (_currentMode != ApsFeedMode.live || _isModeMenuOpen) return;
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

  /// Load date summary for week/month view - calls /aps-feed/date-summary API
  Future<void> _loadDateSummary() async {
    setState(() {
      _isLoadingHistorical = true;
      _dateSummary.clear();
      _historicalItems.clear();
      _selectedDate = null;
    });

    String? dateToLoad;

    try {
      final now = DateTime.now();
      final int daysBack = _currentMode == ApsFeedMode.month ? 30 : 7;
      final startDate = DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: daysBack)));
      final endDate = DateFormat('yyyy-MM-dd').format(now);

      final queryParams = {
        'start_date': startDate,
        'end_date': endDate,
      };

      if (widget.ownerId != null) {
        queryParams['owner_id'] = widget.ownerId.toString();
      }

      final response = await _apiClient.get(
        '/aps-feed/date-summary',
        queryParameters: queryParams,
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
          // Sort by date descending (most recent first)
          _dateSummary.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));

          // Select the most recent date by default
          if (_dateSummary.isNotEmpty) {
            _selectedDate = _dateSummary.first['date'] as String;
            dateToLoad = _selectedDate;
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading date summary: $e');
    } finally {
      // Only stop the loading spinner here if there are no images to load.
      // If dateToLoad is set, _loadImagesForDate manages its own loading state.
      if (dateToLoad == null) {
        setState(() {
          _isLoadingHistorical = false;
        });
      }
    }

    // Load images AFTER the setState above has completed to avoid the race
    // where the finally block resets _isLoadingHistorical before images arrive.
    if (dateToLoad != null) {
      await _loadImagesForDate(dateToLoad!);
    }
  }

  /// Load images for a specific date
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
      
      final queryParams = {
        'start_date': date,
        'end_date': date,
        'limit': '$limit',
        'page': '$_currentPage',
      };
      
      if (widget.ownerId != null) {
        queryParams['owner_id'] = widget.ownerId.toString();
      }

      final response = await _apiClient.get(
        '/aps-feed',
        queryParameters: queryParams,
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> images = response['data'];
        final List<FeedItem> items = [];
        
        for (final img in images) {
          final vehicle = img['vehicle'] as Map<String, dynamic>?;
          final vehicleName = img['vehicle_name'] ?? vehicle?['vehicle_name'];
          final plateNumber = img['plate_number'] ?? vehicle?['plate_number'];
          
          final item = FeedItem(
            imageUrl: img['image_url'],
            thumbnailUrl: img['thumbnail_url'],
            time: _formatTime(img['captured_at']),
            speed: '${img['speed']?.toStringAsFixed(0) ?? '0'}Km/h',
            event: img['driver_status'] ?? 'Unknown',
            dateTime: _formatDateTime(img['captured_at']),
            currentSpeed: '${img['speed']?.toStringAsFixed(0) ?? '0'} Km/h',
            vehicleName: vehicleName,
            plateNumber: plateNumber,
            capturedAt: img['captured_at'],
            isGIF: img['is_gif'] ?? false,
            frameCount: img['frame_count'] ?? 0,
            vehicleId: img['vehicle_id'] ?? vehicle?['id'],
            latitude: (img['latitude'] as num?)?.toDouble(),
            longitude: (img['longitude'] as num?)?.toDouble(),
          );
          items.add(item);
        }
        
        setState(() {
          _historicalItems.addAll(items);
          _hasMoreImages = items.length >= limit;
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
      
      _fadeController.reset();
      _fadeController.forward();
    }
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

  /// Load more images for pagination
  Future<void> _loadMoreImages() async {
    if (_isLoadingMore || !_hasMoreImages || _selectedDate == null) return;
    await _loadImagesForDate(_selectedDate!, loadMore: true);
  }

  /// Load more images and return the new items (for fullscreen viewer)
  Future<List<FeedItem>> _loadMoreAndReturnItems() async {
    if (_isLoadingMore || !_hasMoreImages || _selectedDate == null) return [];
    
    final previousCount = _historicalItems.length;
    await _loadImagesForDate(_selectedDate!, loadMore: true);
    
    // Return only the newly added items
    if (_historicalItems.length > previousCount) {
      return _historicalItems.sublist(previousCount);
    }
    return [];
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
    // Only add feed items for image type updates with valid imageUrl
    // Skip location/alert updates that don't have images
    if (update.type != 'image') return;
    if (update.imageUrl == null || update.imageUrl!.isEmpty) return;
    if (update.driverStatus == 'Active') return;
    
    // Filter by owner ID if specified (for fleet owner dashboard)
    // Admin dashboard (ownerId = null) shows all updates
    if (widget.ownerId != null && update.ownerId != widget.ownerId) return;

    final eventName = _getEventName(update.driverStatus);
    final istTime = AppDateUtils.toIST(update.timestamp);
    
    setState(() {
      _feedItems.insert(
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
      
      // Keep only the most recent items
      if (_feedItems.length > _maxFeedItems) {
        _feedItems.removeLast();
      }
      
      // Auto-select the newest item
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

  void _openFullscreenViewer() {
    FullscreenImageViewer.show(
      context,
      items: _displayItems,
      initialIndex: _currentIndex,
      onLoadMore: _currentMode != ApsFeedMode.live ? _loadMoreAndReturnItems : null,
      hasMore: _currentMode != ApsFeedMode.live && _hasMoreImages,
    );
  }

  List<FeedItem> get _displayItems {
    if (_currentMode == ApsFeedMode.live) {
      return _feedItems;
    }
    return _historicalItems;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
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
          if ((_currentMode == ApsFeedMode.week || _currentMode == ApsFeedMode.month) && _dateSummary.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildDateSelector(),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: KeyedSubtree(
              key: ValueKey('dashboard-${_currentMode.name}'),
              child: _currentMode == ApsFeedMode.live
                  ? _isModeMenuOpen
                      ? _buildLiveMenuShield()
                      : const LiveWebRtcViewer(roomId: 'default')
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
                                ? Colors.white.withValues(alpha: 0.25)
                                : AppColors.error,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$count',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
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
    
    return SizedBox(
      height: 48,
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
          itemCount: items.length,
          itemBuilder: (context, index) {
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
                    // Event indicator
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
    );
  }
  
  Color _getEventColor(String event) {
    switch (event) {
      case 'Drowsy/Sleeping':
      case 'Sleeping':
        return AppColors.apsEventSleep;
      case 'Fatigue':
      case 'Yawning':
        return AppColors.apsEventFatigue;
      case 'No Face':
      case 'NoFace':
        return AppColors.apsEventNoFace;
      case 'Overspeed':
      case 'OverSpeeding':
        return AppColors.apsEventOverspeed;
      case 'Extreme Overspeed':
      case 'ExtremeOverSpeeding':
        return AppColors.error;
      case 'Rash Driving':
      case 'RashDriving':
        return AppColors.apsEventDistraction;
      default:
        return AppColors.textSecondary;
    }
  }

  Widget _buildEmptyState() {
    String title;
    String subtitle;
    
    switch (_currentMode) {
      case ApsFeedMode.live:
        title = 'No events yet';
        subtitle = 'Events will appear here in real-time';
        break;
      case ApsFeedMode.day:
        title = 'No images today';
        subtitle = 'No event images captured today';
        break;
      case ApsFeedMode.week:
        title = 'No images this week';
        subtitle = 'No event images captured in the last 7 days';
        break;
      case ApsFeedMode.month:
        title = 'No images this month';
        subtitle = 'No event images captured in the last 30 days';
        break;
    }
    
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.background,
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.video,
              size: 48,
              color: AppColors.textSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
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

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: PopupMenuButton<ApsFeedMode>(
        initialValue: _currentMode,
        onOpened: _openModeMenu,
        onCanceled: _closeModeMenu,
        onSelected: (mode) {
          _closeModeMenu();
          _onModeChanged(mode);
        },
        itemBuilder: (context) {
          return ApsFeedMode.values.map((mode) {
            return PopupMenuItem<ApsFeedMode>(
              value: mode,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mode == ApsFeedMode.live) ...[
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
            if (_currentMode == ApsFeedMode.live) ...[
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

  String _getModeLabel(ApsFeedMode mode) {
    switch (mode) {
      case ApsFeedMode.live:
        return 'Live';
      case ApsFeedMode.day:
        return 'Today';
      case ApsFeedMode.week:
        return 'This Week';
      case ApsFeedMode.month:
        return 'This Month';
    }
  }

  Widget _buildFeedContent() {
    final items = _displayItems;
    if (_currentIndex >= items.length) {
      _currentIndex = 0;
    }
    final item = items[_currentIndex];

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: _openFullscreenViewer,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: Colors.black,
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
                    errorBuilder: (context, error, stackTrace) =>
                        _buildPlaceholder(),
                  ),
                )
              else
                _buildPlaceholder(),
              // Eye / fullscreen button — top-right
              Positioned(
                top: 12,
                right: 12,
                child: GestureDetector(
                  onTap: _openFullscreenViewer,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.eye,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              // Event badge — bottom-left, pill shape
              Positioned(
                bottom: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getEventColor(item.event),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.event,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              // Time badge — bottom-right, pill shape
              Positioned(
                bottom: 12,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.clock, size: 12, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        item.time,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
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
