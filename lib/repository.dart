import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'models.dart';
import 'image_search_service.dart';

/// Simple in-memory app state. Keeps a list of clothing items and some helpers.
class AppState extends ChangeNotifier {
  final List<ClothingItem> _items = [];
  final List<ClothingCategory> _categories = [
    ...ClothingCategory.defaults,
  ];
  final ImageSearchService _imageSearchService = ImageSearchService();
  final Map<String, int> _categoryVisibility = {};
  final Map<String, int> _itemVisibility = {};
  final Map<String, List<String>> _categoryTags = {};
  UserProfile _me = const UserProfile(
    id: 'me',
    name: '使用者',
    wardrobeName: '我的衣櫃',
    instagramUrl: null,
    facebookUrl: null,
    shareEmail: null,
  );
  final List<Friend> _friends = [];

  AppState() {
    for (final category in _categories) {
      _categoryVisibility[category.id] = 3;
    }
  }

  UnmodifiableListView<ClothingItem> get items => UnmodifiableListView(_items);
  UnmodifiableListView<ClothingCategory> get categories =>
      UnmodifiableListView(_categories);
  UnmodifiableListView<String> categoryTags(String categoryId) {
    final tags = _categoryTags[categoryId] ?? const <String>[];
    return UnmodifiableListView(tags);
  }
  UserProfile get me => _me;
  UnmodifiableListView<Friend> get friends => UnmodifiableListView(_friends);

  int categoryVisibility(String categoryId) {
    return _categoryVisibility[categoryId] ?? 3;
  }

  int itemVisibility(String itemId) {
    return _itemVisibility[itemId] ?? 3;
  }

  void updateProfile({
    String? name,
    String? wardrobeName,
    String? avatarPath,
    String? instagramUrl,
    String? facebookUrl,
    String? shareEmail,
  }) {
    _me = _me.copyWith(
      name: name,
      wardrobeName: wardrobeName,
      avatarPath: avatarPath,
      instagramUrl: instagramUrl,
      facebookUrl: facebookUrl,
      shareEmail: shareEmail,
    );
    notifyListeners();
  }

  void syncFromAuthUser({
    String? uid,
    String? displayName,
    String? email,
  }) {
    final resolvedName = (displayName ?? '').trim();
    String? nextName = resolvedName.isNotEmpty ? resolvedName : null;
    if (nextName == null && email != null && email.contains('@')) {
      final fallback = email.split('@').first.trim();
      if (fallback.isNotEmpty) {
        nextName = fallback;
      }
    }

    final isNewUser = email != null && email != _me.shareEmail;
    final shouldUpdateName = nextName != null &&
        (isNewUser || _me.name.trim().isEmpty || _me.name == '使用者');
    final nextWardrobe =
        nextName != null ? '${nextName}的衣櫃' : null;
    final shouldUpdateWardrobe = nextWardrobe != null &&
        (isNewUser ||
            _me.wardrobeName.trim().isEmpty ||
            _me.wardrobeName == '我的衣櫃');

    if (!shouldUpdateName &&
        !shouldUpdateWardrobe &&
        (email == null || email == _me.shareEmail) &&
        (uid == null || uid == _me.id)) {
      return;
    }

    _me = _me.copyWith(
      id: uid ?? _me.id,
      name: shouldUpdateName ? nextName : null,
      wardrobeName: shouldUpdateWardrobe ? nextWardrobe : null,
      shareEmail: email ?? _me.shareEmail,
    );
    notifyListeners();
  }

  bool _dailyReminder = true;
  bool _weatherReminder = true;
  bool _wardrobeReminder = false;

  bool get dailyReminder => _dailyReminder;
  bool get weatherReminder => _weatherReminder;
  bool get wardrobeReminder => _wardrobeReminder;

  void updateReminderSettings({
    bool? dailyReminder,
    bool? weatherReminder,
    bool? wardrobeReminder,
  }) {
    _dailyReminder = dailyReminder ?? _dailyReminder;
    _weatherReminder = weatherReminder ?? _weatherReminder;
    _wardrobeReminder = wardrobeReminder ?? _wardrobeReminder;
    notifyListeners();
  }

  void addCategory(String label) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return;
    final exists =
        _categories.any((c) => c.label.toLowerCase() == trimmed.toLowerCase());
    if (exists) return;
    final category = ClothingCategory(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      label: trimmed,
      icon: Icons.label_outline,
    );
    _categories.add(category);
    _categoryVisibility[category.id] = 3;
    _categoryTags[category.id] = [];
    notifyListeners();
  }

  void seedDemoData() {
    if (_items.isNotEmpty) return;

    _items.addAll([
      ClothingItem(
        id: 't1',
        name: '白色 T-shirt',
        category: ClothingCategory.top,
        colorNote: '白色 / 純棉',
        tags: ['基本款', '夏天'],
        warmthLevel: 1,
      ),
      ClothingItem(
        id: 't2',
        name: '黑色薄長袖',
        category: ClothingCategory.top,
        colorNote: '黑色',
        tags: ['春秋'],
        warmthLevel: 2,
      ),
      ClothingItem(
        id: 'b1',
        name: '牛仔長褲',
        category: ClothingCategory.bottom,
        colorNote: '深藍',
        tags: ['百搭'],
        warmthLevel: 3,
      ),
      ClothingItem(
        id: 'o1',
        name: '厚羽絨外套',
        category: ClothingCategory.outerwear,
        colorNote: '藏青',
        tags: ['冬天', '超保暖'],
        warmthLevel: 5,
        isWaterResistant: true,
      ),
      ClothingItem(
        id: 's1',
        name: '白色球鞋',
        category: ClothingCategory.shoes,
        colorNote: '白色',
        tags: ['休閒'],
        warmthLevel: 2,
      ),
    ]);
    for (final item in _items) {
      _itemVisibility[item.id] = 3;
    }
    notifyListeners();
  }

  void addItem(ClothingItem item) {
    _items.add(item);
    _itemVisibility[item.id] = _itemVisibility[item.id] ?? 3;
    notifyListeners();
  }

  void updateItem(ClothingItem updated) {
    final idx = _items.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      final previous = _items[idx];
      _items[idx] = updated;
      _itemVisibility[updated.id] = _itemVisibility[updated.id] ?? 3;
      if (previous.imagePaths != updated.imagePaths) {
        _evictImageCaches(previous.imagePaths);
        _evictImageCaches(updated.imagePaths);
      }
      notifyListeners();
    }
  }

  void removeItem(String id) {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final item = _items.removeAt(idx);
      _itemVisibility.remove(item.id);
      _removeHiddenItemFromFriends(item.id);
      _removeItemAssets(item);
      notifyListeners();
    }
  }

  void removeCategory(ClothingCategory category) {
    final removed = _categories.remove(category);
    if (!removed) return;
    _categoryVisibility.remove(category.id);
    _categoryTags.remove(category.id);
    _removeHiddenCategoryFromFriends(category.id);
    final itemsToRemove =
        _items.where((item) => item.category == category).toList();
    for (final item in itemsToRemove) {
      _items.remove(item);
      _itemVisibility.remove(item.id);
      _removeHiddenItemFromFriends(item.id);
      _removeItemAssets(item);
    }
    notifyListeners();
  }

  void setCategoryVisibility(String categoryId, int level) {
    final next = level.clamp(1, 3);
    _categoryVisibility[categoryId] = next;
    notifyListeners();
  }

  void setItemVisibility(String itemId, int level) {
    final next = level.clamp(1, 3);
    _itemVisibility[itemId] = next;
    notifyListeners();
  }

  void addCategoryTag(String categoryId, String tag) {
    final trimmed = tag.trim();
    if (trimmed.isEmpty) return;
    final list = _categoryTags.putIfAbsent(categoryId, () => []);
    final exists = list.any(
      (t) => t.toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) return;
    list.add(trimmed);
    notifyListeners();
  }

  void removeCategoryTag(String categoryId, String tag) {
    final list = _categoryTags[categoryId];
    if (list == null || list.isEmpty) return;
    list.removeWhere((t) => t.toLowerCase() == tag.toLowerCase());
    if (list.isEmpty) {
      _categoryTags.remove(categoryId);
    }
    notifyListeners();
  }

  void addFriend(Friend friend) {
    _friends.add(friend);
    notifyListeners();
  }

  void removeFriend(String id) {
    _friends.removeWhere((f) => f.profile.id == id);
    notifyListeners();
  }

  void updateFriend(Friend friend) {
    final idx = _friends.indexWhere((f) => f.profile.id == friend.profile.id);
    if (idx == -1) return;
    _friends[idx] = friend;
    notifyListeners();
  }

  bool _canSeeCategory(Friend friend, ClothingCategory category) {
    if (!friend.share.shared) return false;
    if (friend.share.hiddenCategoryIds.contains(category.id)) return false;
    return categoryVisibility(category.id) <= friend.share.level.rank;
  }

  bool _canSeeItem(Friend friend, ClothingItem item) {
    if (!friend.share.shared) return false;
    if (friend.share.hiddenItemIds.contains(item.id)) return false;
    if (categoryVisibility(item.category.id) > friend.share.level.rank) {
      return false;
    }
    return itemVisibility(item.id) <= friend.share.level.rank;
  }

  List<ClothingCategory> visibleCategoriesForFriend(Friend friend) {
    return _categories.where((c) => _canSeeCategory(friend, c)).toList();
  }

  List<ClothingItem> visibleItemsForFriend(Friend friend) {
    return _items.where((item) => _canSeeItem(friend, item)).toList();
  }

  void _removeHiddenCategoryFromFriends(String categoryId) {
    for (var i = 0; i < _friends.length; i++) {
      final friend = _friends[i];
      if (!friend.share.hiddenCategoryIds.contains(categoryId)) continue;
      final nextHidden = Set<String>.from(friend.share.hiddenCategoryIds)
        ..remove(categoryId);
      _friends[i] = friend.copyWith(
        share: friend.share.copyWith(hiddenCategoryIds: nextHidden),
      );
    }
  }

  void _removeHiddenItemFromFriends(String itemId) {
    for (var i = 0; i < _friends.length; i++) {
      final friend = _friends[i];
      if (!friend.share.hiddenItemIds.contains(itemId)) continue;
      final nextHidden = Set<String>.from(friend.share.hiddenItemIds)
        ..remove(itemId);
      _friends[i] = friend.copyWith(
        share: friend.share.copyWith(hiddenItemIds: nextHidden),
      );
    }
  }

  List<ClothingItem> searchByKeyword(String keyword) {
    if (keyword.trim().isEmpty) return _items;
    final lower = keyword.toLowerCase();
    return _items.where((item) {
      final inName = item.name.toLowerCase().contains(lower);
      final inColor = (item.colorNote ?? '').toLowerCase().contains(lower);
      final inTags = item.tags.any((t) => t.toLowerCase().contains(lower));
      return inName || inColor || inTags;
    }).toList();
  }

  Future<List<ClothingItem>> searchByImage(
    String imagePath, {
    int limit = 12,
    double minScore = 0.6,
  }) async {
    final results = await _imageSearchService.searchByImage(
      imagePath,
      _items,
      limit: limit,
      minScore: minScore,
    );
    return results.map((e) => e.item).toList();
  }

  void _evictImageCache(String? path) {
    if (path == null) return;
    _imageSearchService.evict(path);
  }

  void _evictImageCaches(List<String> paths) {
    for (final path in paths) {
      _imageSearchService.evict(path);
    }
  }

  void _removeItemAssets(ClothingItem item) {
    _evictImageCaches(item.imagePaths);
    for (final path in item.imagePaths) {
      try {
        final f = File(path);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
  }

  OutfitSuggestion suggestOutfit(WeatherInfo weather) {
    final temp = weather.temperatureC;
    final wind = weather.windKph;
    final precipitation = weather.precipitationMm;

    final isRainy = precipitation >= 0.3 ||
        weather.condition == WeatherCondition.rainy ||
        weather.condition == WeatherCondition.stormy;
    final isStormy = weather.condition == WeatherCondition.stormy;
    final isWindy = wind >= 20;
    final isStrongWind = wind >= 30;

    int targetWarmth;
    if (temp >= 30) {
      targetWarmth = 1;
    } else if (temp >= 24) {
      targetWarmth = 2;
    } else if (temp >= 18) {
      targetWarmth = 3;
    } else if (temp >= 12) {
      targetWarmth = 4;
    } else {
      targetWarmth = 5;
    }

    if (isWindy && temp < 28) {
      targetWarmth = (targetWarmth + 1).clamp(1, 5).toInt();
    }
    if (isStrongWind && temp < 24) {
      targetWarmth = (targetWarmth + 1).clamp(1, 5).toInt();
    }
    if (precipitation >= 5) {
      targetWarmth = (targetWarmth + 1).clamp(1, 5).toInt();
    }

    bool needOuter = temp < 20;
    if (isWindy && temp < 28) needOuter = true;
    if (isStrongWind) needOuter = true;
    if (isRainy && temp < 30) needOuter = true;

    final bool needWaterResistant =
        isRainy || isStormy || precipitation >= 1.0;

    ClothingItem? pickBest(ClothingCategory category) {
      final candidates = _items.where((e) => e.category == category).toList();
      if (candidates.isEmpty) return null;
      candidates.sort((a, b) {
        final diffA = (a.warmthLevel - targetWarmth).abs();
        final diffB = (b.warmthLevel - targetWarmth).abs();
        return diffA.compareTo(diffB);
      });
      return candidates.first;
    }

    ClothingItem? outer;
    if (needOuter) {
      final outers =
          _items.where((e) => e.category == ClothingCategory.outerwear);
      if (outers.isNotEmpty) {
        var candidates = outers.toList();
        if (needWaterResistant) {
          final waterOnes =
              candidates.where((e) => e.isWaterResistant).toList();
          if (waterOnes.isNotEmpty) candidates = waterOnes;
        }
        candidates.sort((a, b) {
          final diffA = (a.warmthLevel - targetWarmth).abs();
          final diffB = (b.warmthLevel - targetWarmth).abs();
          return diffA.compareTo(diffB);
        });
        outer = candidates.first;
      }
    }

    final top = pickBest(ClothingCategory.top);
    final bottom = pickBest(ClothingCategory.bottom);

    final others = _items
        .where((e) =>
            e.category != ClothingCategory.top &&
            e.category != ClothingCategory.bottom &&
            e.category != ClothingCategory.outerwear)
        .take(3)
        .toList();

    return OutfitSuggestion(
        top: top, bottom: bottom, outerwear: outer, others: others);
  }
}
