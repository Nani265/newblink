import 'package:equatable/equatable.dart';

class ApsStats extends Equatable {
  final AlertsData? alerts;
  final List<RiskTimeframe> riskAnalysis;
  final SpeedAnalysis? speedAnalysis;
  final List<CriticalEventPoint> criticalEventsChart;
  final ApsScoreData? apsScore;
  final int? vehicleId;
  final String? vehicleName;

  const ApsStats({
    this.alerts,
    this.riskAnalysis = const [],
    this.speedAnalysis,
    this.criticalEventsChart = const [],
    this.apsScore,
    this.vehicleId,
    this.vehicleName,
  });

  @override
  List<Object?> get props => [alerts, riskAnalysis, speedAnalysis, criticalEventsChart, apsScore, vehicleId, vehicleName];
}

class AlertsData extends Equatable {
  final int totalAlerts;
  final int fatigueEvents;
  final int overspeedEvents;
  final int distractionEvents;
  final int sleepEvents;
  final int noFaceEvents;

  const AlertsData({
    required this.totalAlerts,
    required this.fatigueEvents,
    required this.overspeedEvents,
    required this.distractionEvents,
    this.sleepEvents = 0,
    required this.noFaceEvents,
  });

  @override
  List<Object?> get props => [
        totalAlerts,
        fatigueEvents,
        overspeedEvents,
        distractionEvents,
        sleepEvents,
        noFaceEvents,
      ];
}

enum RiskLevel { high, low }

class RiskTimeframe extends Equatable {
  final String timeframe;
  final int value;
  final int percentage;
  final RiskLevel riskLevel;

  const RiskTimeframe({
    required this.timeframe,
    required this.value,
    required this.percentage,
    required this.riskLevel,
  });

  @override
  List<Object?> get props => [timeframe, value, percentage, riskLevel];
}

class SpeedAnalysis extends Equatable {
  final List<SpeedDataPoint> speedData;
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

  const SpeedAnalysis({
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

  @override
  List<Object?> get props => [
        speedData,
        currentAvg,
        highestAvg,
        lowestAvg,
        currentChange,
        highestChange,
        lowestChange,
        currentSpeed,
        accelAvg,
        accelHighest,
        accelLowest,
      ];
}

class SpeedDataPoint extends Equatable {
  final String timeframe;
  final double speed;
  final double acceleration;

  const SpeedDataPoint({
    required this.timeframe,
    required this.speed,
    this.acceleration = 0,
  });

  @override
  List<Object?> get props => [timeframe, speed, acceleration];
}

class CriticalEventPoint extends Equatable {
  final String timeframe;
  final int count;
  final int fatigue;
  final int overspeed;
  final int noFace;
  final int sleep;
  final int distraction;

  const CriticalEventPoint({
    required this.timeframe,
    required this.count,
    this.fatigue = 0,
    this.overspeed = 0,
    this.noFace = 0,
    this.sleep = 0,
    this.distraction = 0,
  });

  @override
  List<Object?> get props => [timeframe, count, fatigue, overspeed, noFace, sleep, distraction];
}

class ApsScoreData extends Equatable {
  final double overallScore;
  final double sleepingRating;
  final double yawningRating;
  final double rashDrivingRating;
  final double overspeedingRating;
  final List<DailyApsScore> dailyBreakdown;

  const ApsScoreData({
    required this.overallScore,
    required this.sleepingRating,
    required this.yawningRating,
    required this.rashDrivingRating,
    required this.overspeedingRating,
    this.dailyBreakdown = const [],
  });

  @override
  List<Object?> get props => [
        overallScore,
        sleepingRating,
        yawningRating,
        rashDrivingRating,
        overspeedingRating,
        dailyBreakdown,
      ];
}

class DailyApsScore extends Equatable {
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

  const DailyApsScore({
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

  @override
  List<Object?> get props => [
        date,
        sleepingCount,
        sleepingRating,
        yawningCount,
        yawningRating,
        rashDrivingCount,
        rashDrivingRating,
        overspeedingCount,
        overspeedingRating,
        dailyScore,
      ];
}
