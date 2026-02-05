import 'package:flutter/material.dart';

/// 衣服類別
class ClothingCategory {
  final String id;
  final String label;
  final IconData icon;

  const ClothingCategory({
    required this.id,
    required this.label,
    required this.icon,
  });

  static const top =
      ClothingCategory(id: 'top', label: '上衣', icon: Icons.checkroom);
  static const bottom =
      ClothingCategory(id: 'bottom', label: '下身', icon: Icons.shopping_bag);
  static const outerwear =
      ClothingCategory(id: 'outerwear', label: '外套', icon: Icons.ac_unit);
  static const dress =
      ClothingCategory(id: 'dress', label: '洋裝', icon: Icons.style);
  static const shoes =
      ClothingCategory(id: 'shoes', label: '鞋子', icon: Icons.directions_walk);
  static const accessory =
      ClothingCategory(id: 'accessory', label: '配件', icon: Icons.watch);

  static const List<ClothingCategory> defaults = [
    top,
    bottom,
    outerwear,
    dress,
    shoes,
    accessory,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClothingCategory && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

/// 一件衣服的資料
class ClothingItem {
  final String id;
  final String name;
  final ClothingCategory category;
  final String? colorNote; // 顏色/花紋備註
  final List<String> tags;
  final List<String> imagePaths; // 本機圖片路徑 (最多 5 張)
  final int warmthLevel; // 1(很涼)~5(很保暖)
  final bool isWaterResistant;
  final DateTime createdAt;
  final DateTime? lastWornAt;

  ClothingItem({
    required this.id,
    required this.name,
    required this.category,
    this.colorNote,
    this.tags = const [],
    this.imagePaths = const [],
    this.warmthLevel = 3,
    this.isWaterResistant = false,
    DateTime? createdAt,
    this.lastWornAt,
  }) : createdAt = createdAt ?? DateTime.now();

  String? get primaryImagePath => imagePaths.isEmpty ? null : imagePaths.first;
}

enum ShareLevel {
  level1,
  level2,
  level3,
}

extension ShareLevelExt on ShareLevel {
  int get rank {
    switch (this) {
      case ShareLevel.level1:
        return 1;
      case ShareLevel.level2:
        return 2;
      case ShareLevel.level3:
        return 3;
    }
  }

  String get label {
    switch (this) {
      case ShareLevel.level1:
        return '第1級（最高）';
      case ShareLevel.level2:
        return '第2級';
      case ShareLevel.level3:
        return '第3級（最低）';
    }
  }

  static ShareLevel fromRank(int value) {
    switch (value) {
      case 1:
        return ShareLevel.level1;
      case 2:
        return ShareLevel.level2;
      default:
        return ShareLevel.level3;
    }
  }
}

class UserProfile {
  final String id;
  final String name;
  final String wardrobeName;
  final String? avatarPath;
  final String? instagramUrl;
  final String? facebookUrl;
  final String? shareEmail;
  static const _unset = Object();

  const UserProfile({
    required this.id,
    required this.name,
    required this.wardrobeName,
    this.avatarPath,
    this.instagramUrl,
    this.facebookUrl,
    this.shareEmail,
  });

  UserProfile copyWith({
    String? id,
    String? name,
    String? wardrobeName,
    String? avatarPath,
    Object? instagramUrl = _unset,
    Object? facebookUrl = _unset,
    Object? shareEmail = _unset,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      wardrobeName: wardrobeName ?? this.wardrobeName,
      avatarPath: avatarPath ?? this.avatarPath,
      instagramUrl: instagramUrl == _unset
          ? this.instagramUrl
          : instagramUrl as String?,
      facebookUrl: facebookUrl == _unset
          ? this.facebookUrl
          : facebookUrl as String?,
      shareEmail:
          shareEmail == _unset ? this.shareEmail : shareEmail as String?,
    );
  }
}

class FriendProfile {
  final String id;
  final String name;
  final String wardrobeName;
  final String? avatarPath;

  const FriendProfile({
    required this.id,
    required this.name,
    required this.wardrobeName,
    this.avatarPath,
  });

  FriendProfile copyWith({
    String? name,
    String? wardrobeName,
    String? avatarPath,
  }) {
    return FriendProfile(
      id: id,
      name: name ?? this.name,
      wardrobeName: wardrobeName ?? this.wardrobeName,
      avatarPath: avatarPath ?? this.avatarPath,
    );
  }
}

class FriendShare {
  final bool shared;
  final ShareLevel level;
  final Set<String> hiddenCategoryIds;
  final Set<String> hiddenItemIds;

  const FriendShare({
    required this.shared,
    required this.level,
    this.hiddenCategoryIds = const {},
    this.hiddenItemIds = const {},
  });

  FriendShare copyWith({
    bool? shared,
    ShareLevel? level,
    Set<String>? hiddenCategoryIds,
    Set<String>? hiddenItemIds,
  }) {
    return FriendShare(
      shared: shared ?? this.shared,
      level: level ?? this.level,
      hiddenCategoryIds: hiddenCategoryIds ?? this.hiddenCategoryIds,
      hiddenItemIds: hiddenItemIds ?? this.hiddenItemIds,
    );
  }
}

class Friend {
  final FriendProfile profile;
  final FriendShare share;

  const Friend({
    required this.profile,
    required this.share,
  });

  Friend copyWith({
    FriendProfile? profile,
    FriendShare? share,
  }) {
    return Friend(
      profile: profile ?? this.profile,
      share: share ?? this.share,
    );
  }
}

/// 天氣狀況
enum WeatherCondition {
  sunny,
  cloudy,
  rainy,
  stormy,
  snowy,
  windy,
}

extension WeatherConditionExt on WeatherCondition {
  String get label {
    switch (this) {
      case WeatherCondition.sunny:
        return '晴天';
      case WeatherCondition.cloudy:
        return '多雲';
      case WeatherCondition.rainy:
        return '雨天';
      case WeatherCondition.stormy:
        return '暴雨';
      case WeatherCondition.snowy:
        return '下雪';
      case WeatherCondition.windy:
        return '有風';
    }
  }

  IconData get icon {
    switch (this) {
      case WeatherCondition.sunny:
        return Icons.wb_sunny;
      case WeatherCondition.cloudy:
        return Icons.cloud;
      case WeatherCondition.rainy:
        return Icons.umbrella;
      case WeatherCondition.stormy:
        return Icons.thunderstorm;
      case WeatherCondition.snowy:
        return Icons.ac_unit;
      case WeatherCondition.windy:
        return Icons.air;
    }
  }
}

/// 簡單天氣資料
class WeatherInfo {
  final double temperatureC;
  final WeatherCondition condition;
  final String description;
  final double windKph;
  final double precipitationMm;

  WeatherInfo({
    required this.temperatureC,
    required this.condition,
    required this.description,
    required this.windKph,
    required this.precipitationMm,
  });
}

/// 根據天氣推薦的穿搭 (上身 / 下身 / 其他)
class OutfitSuggestion {
  final ClothingItem? top;
  final ClothingItem? bottom;
  final ClothingItem? outerwear;
  final List<ClothingItem> others;

  OutfitSuggestion({
    this.top,
    this.bottom,
    this.outerwear,
    this.others = const [],
  });

  bool get isEmpty =>
      top == null && bottom == null && outerwear == null && others.isEmpty;
}
