import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/fullscreen_image_viewer.dart';

enum DriverApsFeedMode { day, week, month }

class DriverApsFeedCard extends StatefulWidget {
  final int driverId;
  final bool useDetailedLayout;

  const DriverApsFeedCard({super.key, required this.driverId, this.useDetailedLayout = false});

  @override
  State<DriverApsFeedCard> createState() => _DriverApsFeedCardState();
}

class _DriverApsFeedCardState extends State<DriverApsFeedCard> with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  final List<FeedItem> _historicalItems = [];
  late final ApiClient _apiClient;
  static const int _initialLoadLimit = 10;
  static const int _loadMoreLimit = 10;
  DriverApsFeedMode _currentMode = DriverApsFeedMode.month;
  
  bool _isLoadingHistorical = false;
  bool _isLoadingMore = false;
  bool _hasMoreImages = true;
  int _currentPage = 1;
  final ScrollController _thumbnailScrollController = ScrollController();
  final ScrollController _dateSelectorScrollController = ScrollController();
  bool _dateCanScrollLeft = false;
  bool _dateCanScrollRight = false;
  String? _selectedDate;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  
  final List<Map<String, dynamic>> _dateSummary = [];

  @override
  void initState() {
    super.initState();
    _apiClient = sl<ApiClient>();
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
    
    _loadHistoricalImages(DriverApsFeedMode.month, isInitialLoad: true);
  }

  @override
  void dispose() {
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

  void _onModeChanged(DriverApsFeedMode mode) {
    if (_currentMode == mode) return;

    setState(() {
      _currentMode = mode;
      _currentIndex = 0;
      _currentPage = 1;
      _hasMoreImages = true;
    });

    _loadHistoricalImages(mode, isInitialLoad: true);
  }

  Future<void> _loadHistoricalImages(DriverApsFeedMode mode, {bool isInitialLoad = false}) async {
    if (isInitialLoad) {
      setState(() {
        _isLoadingHistorical = true;
        _historicalItems.clear();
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

      if (mode == DriverApsFeedMode.day) {
        startDate = endDate;
      } else if (mode == DriverApsFeedMode.week) {
        startDate = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 7)));
      } else {
        startDate = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 30)));
      }

      if ((mode == DriverApsFeedMode.week || mode == DriverApsFeedMode.month) && isInitialLoad) {
        await _loadDateSummary(startDate, endDate);
        if (_dateSummary.isNotEmpty) {
          _selectedDate = _dateSummary.first['date'];
          await _loadImagesForDate(_selectedDate!);
        }
        return;
      }

      final limit = isInitialLoad ? _initialLoadLimit : _loadMoreLimit;
      final response = await _apiClient.get(
        '/driver-feed/${widget.driverId}',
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

  Future<void> _loadDateSummary(String startDate, String endDate) async {
    try {
      final response = await _apiClient.get(
        '/driver-feed/${widget.driverId}/date-summary',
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
        '/driver-feed/${widget.driverId}',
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
        vehicleName: img['vehicle']?['vehicle_name'] ?? img['vehicle_name'],
        plateNumber: img['vehicle']?['plate_number'] ?? img['plate_number'],
        capturedAt: img['captured_at'],
        isGIF: img['is_gif'] ?? false,
        frameCount: img['frame_count'] ?? 0,
        vehicleId: img['vehicle_id'] ?? 0,
        latitude: (img['latitude'] as num?)?.toDouble(),
        longitude: (img['longitude'] as num?)?.toDouble(),
      );
      items.add(item);
    }
    return items;
  }

  Future<void> _loadMoreImages() async {
    if (_isLoadingMore || !_hasMoreImages) return;
    
    if ((_currentMode == DriverApsFeedMode.week || _currentMode == DriverApsFeedMode.month) && _selectedDate != null) {
      await _loadImagesForDate(_selectedDate!, loadMore: true);
    } else {
      await _loadHistoricalImages(_currentMode, isInitialLoad: false);
    }
  }

  Future<List<FeedItem>> _loadMoreAndReturnItems() async {
    if (_isLoadingMore || !_hasMoreImages) return [];
    
    final previousCount = _historicalItems.length;
    
    if ((_currentMode == DriverApsFeedMode.week || _currentMode == DriverApsFeedMode.month) && _selectedDate != null) {
      await _loadImagesForDate(_selectedDate!, loadMore: true);
    } else {
      await _loadHistoricalImages(_currentMode, isInitialLoad: false);
    }
    
    if (_historicalItems.length > previousCount) {
      return _historicalItems.sublist(previousCount);
    }
    return [];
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
    if (_historicalItems.isEmpty) return;
    
    FullscreenImageViewer.show(
      context,
      items: _historicalItems,
      initialIndex: _currentIndex,
      onLoadMore: _loadMoreAndReturnItems,
      hasMore: _hasMoreImages,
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
                  if (_historicalItems.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_historicalItems.length}',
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
          if ((_currentMode == DriverApsFeedMode.week || _currentMode == DriverApsFeedMode.month) && _dateSummary.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildDateSelector(),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: _isLoadingHistorical
                ? _buildLoadingState()
                : _historicalItems.isEmpty
                    ? _buildEmptyState()
                    : FadeTransition(
                        opacity: _fadeAnimation,
                        child: _buildFeedContent(),
                      ),
          ),
          if (_historicalItems.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildThumbnailStrip(),
          ],
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModeButton('Day', DriverApsFeedMode.day),
          _buildModeButton('Week', DriverApsFeedMode.week),
          _buildModeButton('Month', DriverApsFeedMode.month),
        ],
      ),
    );
  }

  Widget _buildModeButton(String label, DriverApsFeedMode mode) {
    final isSelected = _currentMode == mode;
    return GestureDetector(
      onTap: () => _onModeChanged(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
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

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.video,
            size: 48,
            color: AppColors.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            'No APS events found',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Events will appear when the driver is detected via face recognition',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.textSecondary.withValues(alpha: 0.7),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFeedContent() {
    if (_historicalItems.isEmpty) return _buildEmptyState();
    
    final currentItem = _historicalItems[_currentIndex];
    
    return GestureDetector(
      onTap: _openFullscreenViewer,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              currentItem.imageUrl ?? '',
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: AppColors.background,
                child: const Center(
                  child: Icon(LucideIcons.imageOff, color: AppColors.textSecondary),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _getEventColor(currentItem.event).withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _getEventName(currentItem.event),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                currentItem.time,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          if (currentItem.vehicleName != null)
            Positioned(
              bottom: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  currentItem.vehicleName!,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          Positioned(
            bottom: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.gauge, size: 12, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    currentItem.speed,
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
    );
  }

  Color _getEventColor(String event) {
    switch (event) {
      case 'Sleeping':
        return AppColors.error;
      case 'Yawning':
        return const Color(0xFFFF9F43);
      case 'NoFace':
        return AppColors.textSecondary;
      case 'OverSpeeding':
      case 'ExtremeOverSpeeding':
        return const Color(0xFFFF9F43);
      case 'RashDriving':
        return AppColors.error;
      default:
        return AppColors.primary;
    }
  }

  Widget _buildThumbnailStrip() {
    final items = _historicalItems;
    if (items.isEmpty) return const SizedBox.shrink();
    
    final showLoadingIndicator = _hasMoreImages;
    final itemCount = items.length + (showLoadingIndicator ? 1 : 0);
    
    return SizedBox(
      height: 48,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
          },
        ),
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollEndNotification) {
              final metrics = notification.metrics;
              if (metrics.pixels >= metrics.maxScrollExtent - 100) {
                _loadMoreImages();
              }
            }
            return false;
          },
          child: ListView.builder(
            controller: _thumbnailScrollController,
            scrollDirection: Axis.horizontal,
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index >= items.length) {
                return Container(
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
                    child: Image.network(
                      item.thumbnailUrl ?? item.imageUrl ?? '',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: AppColors.background,
                        child: const Icon(LucideIcons.imageOff, size: 16, color: AppColors.textSecondary),
                      ),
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
}
