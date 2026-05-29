import '../../domain/entities/aps_stats.dart';

class ApsStatsModel {
  final AlertsDataModel? alerts;
  final List<RiskTimeframeModel> riskAnalysis;
  final SpeedAnalysisModel? speedAnalysis;
  final List<CriticalEventPointModel> criticalEventsChart;
  final ApsScoreDataModel? apsScore;
  final int? vehicleId;
  final String? vehicleName;

  ApsStatsModel({
    this.alerts,
    this.riskAnalysis = const [],
    this.speedAnalysis,
    this.criticalEventsChart = const [],
    this.apsScore,
    this.vehicleId,
    this.vehicleName,
  });

  factory ApsStatsModel.fromJson(Map<String, dynamic> json) {
    return ApsStatsModel(
      alerts: json['alerts'] != null
          ? AlertsDataModel.fromJson(json['alerts'])
          : null,
      riskAnalysis: json['risk_analysis'] != null
          ? (json['risk_analysis'] as List)
              .map((e) => RiskTimeframeModel.fromJson(e))
              .toList()
          : [],
      speedAnalysis: json['speed_analysis'] != null
          ? SpeedAnalysisModel.fromJson(json['speed_analysis'])
          : null,
      criticalEventsChart: json['critical_events_chart'] != null
          ? (json['critical_events_chart'] as List)
              .map((e) => CriticalEventPointModel.fromJson(e))
              .toList()
          : [],
      apsScore: json['aps_score'] != null
          ? ApsScoreDataModel.fromJson(json['aps_score'])
          : null,
      vehicleId: json['vehicle_id'],
      vehicleName: json['vehicle_name'],
    );
  }

  ApsStats toEntity() => ApsStats(
        alerts: alerts?.toEntity(),
        riskAnalysis: riskAnalysis.map((e) => e.toEntity()).toList(),
        speedAnalysis: speedAnalysis?.toEntity(),
        criticalEventsChart: criticalEventsChart.map((e) => e.toEntity()).toList(),
        apsScore: apsScore?.toEntity(),
        vehicleId: vehicleId,
        vehicleName: vehicleName,
      );
}

class AlertsDataModel {
  final int totalAlerts;
  final int fatigueEvents;
  final int overspeedEvents;
  final int distractionEvents;
  final int sleepEvents;
  final int noFaceEvents;

  AlertsDataModel({
    required this.totalAlerts,
    required this.fatigueEvents,
    required this.overspeedEvents,
    required this.distractionEvents,
    this.sleepEvents = 0,
    required this.noFaceEvents,
  });

  factory AlertsDataModel.fromJson(Map<String, dynamic> json) {
    return AlertsDataModel(
      totalAlerts: json['total_alerts'] ?? 0,
      fatigueEvents: json['fatigue_events'] ?? 0,
      overspeedEvents: json['overspeed_events'] ?? 0,
      distractionEvents: json['distraction_events'] ?? 0,
      sleepEvents: json['sleep_events'] ?? 0,
      noFaceEvents: json['no_face_events'] ?? 0,
    );
  }

  AlertsData toEntity() => AlertsData(
        totalAlerts: totalAlerts,
        fatigueEvents: fatigueEvents,
        overspeedEvents: overspeedEvents,
        distractionEvents: distractionEvents,
        sleepEvents: sleepEvents,
        noFaceEvents: noFaceEvents,
      );
}

class RiskTimeframeModel {
  final String timeframe;
  final int value;
  final int percentage;
  final String riskLevel;

  RiskTimeframeModel({
    required this.timeframe,
    required this.value,
    required this.percentage,
    required this.riskLevel,
  });

  factory RiskTimeframeModel.fromJson(Map<String, dynamic> json) {
    return RiskTimeframeModel(
      timeframe: json['timeframe'] ?? '',
      value: json['value'] ?? 0,
      percentage: json['percentage'] ?? 0,
      riskLevel: (json['risk_level'] as String?) ?? 'low',
    );
  }

  RiskTimeframe toEntity() => RiskTimeframe(
        timeframe: timeframe,
        value: value,
        percentage: percentage,
        riskLevel: riskLevel == 'high' ? RiskLevel.high : RiskLevel.low,
      );
}

class SpeedAnalysisModel {
  final List<SpeedDataPointModel> speedData;
  final double currentAvg;
  final double highestAvg;
  final double lowestAvg;
  final double currentChange;
  final double highestChange;
  final double lowestChange;
  final double currentSpeed;
  // Acceleration stats
  final double accelAvg;
  final double accelHighest;
  final double accelLowest;

  SpeedAnalysisModel({
    this.speedData = const [],
    required this.currentAvg,
    required this.highestAvg,
    required this.lowestAvg,
    required this.currentChange,
    required this.highestChange,
    required this.lowestChange,
    this.currentSpeed = 0,
    this.accelAvg = 0,
    this.accelHighest = 0,
    this.accelLowest = 0,
  });

  factory SpeedAnalysisModel.fromJson(Map<String, dynamic> json) {
    return SpeedAnalysisModel(
      speedData: json['speed_data'] != null
          ? (json['speed_data'] as List)
              .map((e) => SpeedDataPointModel.fromJson(e))
              .toList()
          : [],
      currentAvg: (json['current_avg'] ?? 0).toDouble(),
      highestAvg: (json['highest_avg'] ?? 0).toDouble(),
      lowestAvg: (json['lowest_avg'] ?? 0).toDouble(),
      currentChange: (json['current_change'] ?? 0).toDouble(),
      highestChange: (json['highest_change'] ?? 0).toDouble(),
      lowestChange: (json['lowest_change'] ?? 0).toDouble(),
      currentSpeed: (json['current_speed'] ?? 0).toDouble(),
      accelAvg: (json['accel_avg'] ?? 0).toDouble(),
      accelHighest: (json['accel_highest'] ?? 0).toDouble(),
      accelLowest: (json['accel_lowest'] ?? 0).toDouble(),
    );
  }

  SpeedAnalysis toEntity() => SpeedAnalysis(
        speedData: speedData.map((e) => e.toEntity()).toList(),
        currentAvg: currentAvg,
        highestAvg: highestAvg,
        lowestAvg: lowestAvg,
        currentChange: currentChange,
        highestChange: highestChange,
        lowestChange: lowestChange,
        currentSpeed: currentSpeed,
        accelAvg: accelAvg,
        accelHighest: accelHighest,
        accelLowest: accelLowest,
      );
}

class SpeedDataPointModel {
  final String timeframe;
  final double speed;
  final double acceleration;

  SpeedDataPointModel({
    required this.timeframe,
    required this.speed,
    this.acceleration = 0,
  });

  factory SpeedDataPointModel.fromJson(Map<String, dynamic> json) {
    return SpeedDataPointModel(
      timeframe: json['timeframe'] ?? '',
      speed: (json['speed'] ?? 0).toDouble(),
      acceleration: (json['acceleration'] ?? 0).toDouble(),
    );
  }

  SpeedDataPoint toEntity() => SpeedDataPoint(
        timeframe: timeframe,
        speed: speed,
        acceleration: acceleration,
      );
}

class CriticalEventPointModel {
  final String timeframe;
  final int count;
  final int fatigue;
  final int overspeed;
  final int noFace;
  final int sleep;
  final int distraction;

  CriticalEventPointModel({
    required this.timeframe,
    required this.count,
    this.fatigue = 0,
    this.overspeed = 0,
    this.noFace = 0,
    this.sleep = 0,
    this.distraction = 0,
  });

  factory CriticalEventPointModel.fromJson(Map<String, dynamic> json) {
    return CriticalEventPointModel(
      timeframe: json['timeframe'] ?? '',
      count: json['count'] ?? 0,
      fatigue: json['fatigue'] ?? 0,
      overspeed: json['overspeed'] ?? 0,
      noFace: json['no_face'] ?? 0,
      sleep: json['sleep'] ?? 0,
      distraction: json['distraction'] ?? 0,
    );
  }

  CriticalEventPoint toEntity() => CriticalEventPoint(
        timeframe: timeframe,
        count: count,
        fatigue: fatigue,
        overspeed: overspeed,
        noFace: noFace,
        sleep: sleep,
        distraction: distraction,
      );
}

class ApsScoreDataModel {
  final double overallScore;
  final double sleepingRating;
  final double yawningRating;
  final double rashDrivingRating;
  final double overspeedingRating;
  final List<DailyApsScoreModel> dailyBreakdown;

  ApsScoreDataModel({
    required this.overallScore,
    required this.sleepingRating,
    required this.yawningRating,
    required this.rashDrivingRating,
    required this.overspeedingRating,
    this.dailyBreakdown = const [],
  });

  factory ApsScoreDataModel.fromJson(Map<String, dynamic> json) {
    return ApsScoreDataModel(
      overallScore: (json['overall_score'] ?? 0).toDouble(),
      sleepingRating: (json['sleeping_rating'] ?? 0).toDouble(),
      yawningRating: (json['yawning_rating'] ?? 0).toDouble(),
      rashDrivingRating: (json['rash_driving_rating'] ?? 0).toDouble(),
      overspeedingRating: (json['overspeeding_rating'] ?? 0).toDouble(),
      dailyBreakdown: json['daily_breakdown'] != null
          ? (json['daily_breakdown'] as List)
              .map((e) => DailyApsScoreModel.fromJson(e))
              .toList()
          : [],
    );
  }

  ApsScoreData toEntity() => ApsScoreData(
        overallScore: overallScore,
        sleepingRating: sleepingRating,
        yawningRating: yawningRating,
        rashDrivingRating: rashDrivingRating,
        overspeedingRating: overspeedingRating,
        dailyBreakdown: dailyBreakdown.map((e) => e.toEntity()).toList(),
      );
}

class DailyApsScoreModel {
  final String date;
  final int sleepingCount;
  final double sleepingRating;
  final int yawningCount;
  final double yawningRating;
  final int rashDrivingCount;
  final double rashDrivingRating;
  final int overspeedingCount;
  final double overspeedingRating;
  final double dailyScore;

  DailyApsScoreModel({
    required this.date,
    required this.sleepingCount,
    required this.sleepingRating,
    required this.yawningCount,
    required this.yawningRating,
    required this.rashDrivingCount,
    required this.rashDrivingRating,
    required this.overspeedingCount,
    required this.overspeedingRating,
    required this.dailyScore,
  });

  factory DailyApsScoreModel.fromJson(Map<String, dynamic> json) {
    return DailyApsScoreModel(
      date: json['date'] ?? '',
      sleepingCount: json['sleeping_count'] ?? 0,
      sleepingRating: (json['sleeping_rating'] ?? 0).toDouble(),
      yawningCount: json['yawning_count'] ?? 0,
      yawningRating: (json['yawning_rating'] ?? 0).toDouble(),
      rashDrivingCount: json['rash_driving_count'] ?? 0,
      rashDrivingRating: (json['rash_driving_rating'] ?? 0).toDouble(),
      overspeedingCount: json['overspeeding_count'] ?? 0,
      overspeedingRating: (json['overspeeding_rating'] ?? 0).toDouble(),
      dailyScore: (json['daily_score'] ?? 0).toDouble(),
    );
  }

  DailyApsScore toEntity() => DailyApsScore(
        date: date,
        sleepingCount: sleepingCount,
        sleepingRating: sleepingRating,
        yawningCount: yawningCount,
        yawningRating: yawningRating,
        rashDrivingCount: rashDrivingCount,
        rashDrivingRating: rashDrivingRating,
        overspeedingCount: overspeedingCount,
        overspeedingRating: overspeedingRating,
        dailyScore: dailyScore,
      );
}
