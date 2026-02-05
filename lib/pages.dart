import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import 'background_removal_service.dart';
import 'models.dart';
import 'repository.dart';
import 'services/auth_service.dart';
import 'services/social_service.dart';
import 'weather_service.dart';
import 'try_on_overlay.dart';

/// Helper: safe preview for local paths or web URLs.
Widget _fileImagePreview(String? path,
    {double width = 48,
    double height = 48,
    IconData? fallbackIcon,
    BoxFit fit = BoxFit.cover}) {
  fallbackIcon ??= Icons.image;
  if (path == null) return CircleAvatar(child: Icon(fallbackIcon));
  if (kIsWeb) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (c, e, s) => CircleAvatar(child: Icon(fallbackIcon)),
      ),
    );
  }
  try {
    final f = File(path);
    if (!f.existsSync()) return CircleAvatar(child: Icon(fallbackIcon));
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.file(
        f,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (c, e, s) => CircleAvatar(child: Icon(fallbackIcon)),
      ),
    );
  } catch (_) {
    return CircleAvatar(child: Icon(fallbackIcon));
  }
}

Widget _avatarCircle(String? path, String label, {double size = 56}) {
  if (path == null) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFFF3EEE8),
      child: Text(
        label.isNotEmpty ? label.characters.first : '?',
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: Color(0xFF6D1F2A),
        ),
      ),
    );
  }
  if (kIsWeb) {
    return CircleAvatar(
      radius: size / 2,
      backgroundImage: NetworkImage(path),
      backgroundColor: const Color(0xFFF3EEE8),
    );
  }
  final file = File(path);
  if (!file.existsSync()) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFFF3EEE8),
      child: Text(
        label.isNotEmpty ? label.characters.first : '?',
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: Color(0xFF6D1F2A),
        ),
      ),
    );
  }
  return CircleAvatar(
    radius: size / 2,
    backgroundImage: FileImage(file),
    backgroundColor: const Color(0xFFF3EEE8),
  );
}

String _shareLevelLabel(int level) {
  return ShareLevelExt.fromRank(level).label;
}

const String _shareBaseUrl = 'https://e-closet.app/item';

String _buildShareLink(ClothingItem item) {
  return '$_shareBaseUrl/${item.id}';
}

String _buildShareText(ClothingItem item) {
  final link = _buildShareLink(item);
  return '分享我的衣櫃單品：${item.name}\n$link';
}

Future<void> _shareToExternalApps(
  BuildContext context,
  ClothingItem item,
) async {
  final text = _buildShareText(item);
  if (!kIsWeb && item.imagePaths.isNotEmpty) {
    final files = item.imagePaths
        .where((p) => p.trim().isNotEmpty)
        .take(5)
        .map((p) => XFile(p))
        .toList();
    if (files.isNotEmpty) {
      await Share.shareXFiles(files, text: text);
      return;
    }
  }
  await Share.share(text);
}

Future<void> _showShareSheet(
  BuildContext context,
  ClothingItem item,
) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('分享到 Messenger'),
            onTap: () async {
              Navigator.of(ctx).pop();
              await _shareToExternalApps(context, item);
            },
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('分享到 Instagram'),
            onTap: () async {
              Navigator.of(ctx).pop();
              await _shareToExternalApps(context, item);
            },
          ),
          ListTile(
            leading: const Icon(Icons.send_outlined),
            title: const Text('分享到 LINE'),
            onTap: () async {
              Navigator.of(ctx).pop();
              await _shareToExternalApps(context, item);
            },
          ),
        ],
      ),
    ),
  );
}

class AppBackground extends StatelessWidget {
  const AppBackground({super.key});
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: const [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFF7F1EA),
                Color(0xFFF1E7DD),
                Color(0xFFF9F5F0),
              ],
            ),
          ),
        ),
        Positioned(
          top: -120,
          left: -80,
          child: _GlowCircle(size: 260, color: Color(0x26C89B6B)),
        ),
        Positioned(
          top: -80,
          right: -40,
          child: _GlowCircle(size: 220, color: Color(0x1A6D1F2A)),
        ),
        Positioned(
          bottom: -120,
          left: -20,
          child: _GlowCircle(size: 260, color: Color(0x269B6B52)),
        ),
        Positioned(
          bottom: -40,
          right: -120,
          child: _GlowCircle(size: 240, color: Color(0x1AF2D7C3)),
        ),
      ],
    );
  }
}

class _GlowCircle extends StatelessWidget {
  final double size;
  final Color color;

  const _GlowCircle({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color,
            blurRadius: 30,
            spreadRadius: 6,
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;

  const _HeroStat({
    required this.label,
    required this.value,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7DED3)),
            color: const Color(0xFFFFFDFB),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 32,
                width: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3EEE8),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: const Color(0xFF6D1F2A)),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      fontFamily: 'serif',
                      color: Color(0xFF2E2A27),
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF6B625B),
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _SectionHeader({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            height: 18,
            width: 4,
            decoration: BoxDecoration(
              color: const Color(0xFF6D1F2A),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF6C6C6C),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MagazineHero extends StatelessWidget {
  final String title;
  final VoidCallback onAdd;
  final VoidCallback onViewAll;
  final VoidCallback onViewCategories;

  const _MagazineHero({
    required this.title,
    required this.onAdd,
    required this.onViewAll,
    required this.onViewCategories,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE7DED3)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFF7F1EA),
                      Color(0xFFF2E6DB),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -46,
              top: -36,
              child: Container(
                height: 140,
                width: 140,
                decoration: const BoxDecoration(
                  color: Color(0x1A6D1F2A),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: -40,
              bottom: -50,
              child: Container(
                height: 160,
                width: 160,
                decoration: const BoxDecoration(
                  color: Color(0x14C89B6B),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'serif',
                      color: Color(0xFF2E2A27),
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: const Text('新增'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF6D1F2A),
                      foregroundColor: const Color(0xFFFDF8F2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MagazineActionTile(
                          title: '衣服總覽',
                          icon: Icons.grid_view,
                          onTap: onViewAll,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MagazineActionTile(
                          title: '類別',
                          icon: Icons.category_outlined,
                          onTap: onViewCategories,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MagazineActionTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _MagazineActionTile({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFE7DED3)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                height: 34,
                width: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3EEE8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: const Color(0xFF6D1F2A)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2E2A27),
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFFB9AFA4)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? illustration;

  const _EmptyState({
    required this.icon,
    required this.title,
    this.subtitle,
    this.illustration,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            if (illustration != null)
              illustration!
            else
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: const Color(0x1A6D1F2A),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: const Color(0xFF6D1F2A)),
              ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF6C6C6C)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ClothingGridCard extends StatelessWidget {
  final ClothingItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onShare;

  const _ClothingGridCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: item.primaryImagePath != null
                      ? _fileImagePreview(
                          item.primaryImagePath,
                          width: double.infinity,
                          height: double.infinity,
                          fallbackIcon: item.category.icon,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: const Color(0xFFF4F0EA),
                          child: Center(
                            child: Icon(
                              item.category.icon,
                              color: const Color(0xFF6D1F2A),
                              size: 30,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                item.category.label,
                style: const TextStyle(fontSize: 12, color: Color(0xFF6C6C6C)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                    decoration: BoxDecoration(
                      color: const Color(0x1A6D1F2A),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '保暖 ${item.warmthLevel}/5',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6D1F2A),
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.share_outlined),
                    onPressed: onShare,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutfitStoryCard extends StatelessWidget {
  final String label;
  final String reason;
  final ClothingItem? item;

  const _OutfitStoryCard({
    required this.label,
    required this.reason,
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    if (item == null) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0x1A6D1F2A),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6D1F2A),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  item!.category.label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6C6C6C),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: item!.primaryImagePath != null
                      ? _fileImagePreview(
                          item!.primaryImagePath,
                          width: 72,
                          height: 72,
                          fallbackIcon: item!.category.icon,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          height: 72,
                          width: 72,
                          color: const Color(0xFFF4F0EA),
                          child: Icon(
                            item!.category.icon,
                            color: const Color(0xFF6D1F2A),
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item!.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        reason,
                        style: const TextStyle(color: Color(0xFF5C636B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandIllustration extends StatelessWidget {
  const _BrandIllustration({this.size = 120});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      width: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 0,
            top: 12,
            child: Container(
              height: size * 0.7,
              width: size * 0.6,
              decoration: BoxDecoration(
                color: const Color(0xFFF2E8DF),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE3D6CA)),
              ),
            ),
          ),
          Positioned(
            left: 6,
            top: 0,
            child: Container(
              height: size * 0.62,
              width: size * 0.58,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E7),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFEAD9CA)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.checkroom, color: Color(0xFF6D1F2A), size: 28),
                  SizedBox(height: 6),
                  Text(
                    'Capsule',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6D1F2A),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: -6,
            bottom: 4,
            child: Container(
              height: 32,
              width: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF6D1F2A),
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x336D1F2A),
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(Icons.star, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherIllustration extends StatelessWidget {
  const _WeatherIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 60,
            width: 120,
            decoration: BoxDecoration(
              color: const Color(0xFFF4EDE6),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          const Positioned(
            left: 18,
            child: Icon(Icons.wb_sunny, color: Color(0xFFD9A441), size: 28),
          ),
          Positioned(
            right: 20,
            child: Container(
              height: 28,
              width: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFFDF9F5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE7DED3)),
              ),
              child: const Center(
                child: Text(
                  '24°',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6D1F2A),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchIllustration extends StatelessWidget {
  const _SearchIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 58,
            width: 110,
            decoration: BoxDecoration(
              color: const Color(0xFFF5EEE7),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2D6CA)),
            ),
          ),
          const Positioned(
            left: 18,
            child: Icon(Icons.search, color: Color(0xFF6D1F2A), size: 26),
          ),
          Positioned(
            right: 16,
            child: Container(
              height: 18,
              width: 18,
              decoration: BoxDecoration(
                color: const Color(0xFF6D1F2A),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WardrobeIllustration extends StatelessWidget {
  const _WardrobeIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 56,
            width: 110,
            decoration: BoxDecoration(
              color: const Color(0xFFF3ECE5),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2D6CA)),
            ),
          ),
          const Positioned(
            left: 22,
            child: Icon(Icons.checkroom, color: Color(0xFF6D1F2A), size: 24),
          ),
          const Positioned(
            right: 22,
            child: Icon(Icons.layers, color: Color(0xFF8C7B70), size: 22),
          ),
        ],
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
  //HomePage是一個StatefulWidget，有內部狀態覆寫createState並回傳_HomePageState
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  final List<Widget> _pages = const [
    ClosetPage(),
    OutfitHubPage(),
    TryOnPageV2(),
    SocialHubPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          const AppBackground(),
          IndexedStack(index: _index, children: _pages),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.checkroom_outlined),
                  selectedIcon: Icon(Icons.checkroom),
                  label: '衣櫃',
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome),
                  label: '穿搭',
                ),
                NavigationDestination(
                  icon: Icon(Icons.camera_alt),
                  label: '試穿',
                ),
                NavigationDestination(
                  icon: Icon(Icons.account_circle_outlined),
                  label: '帳號',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 1. 衣櫃列表 + 新增衣服
class ClosetPage extends StatelessWidget {
  const ClosetPage({super.key});

  Future<void> _showAddCategoryDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final appState = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新增類別'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: '類別名稱'),
          autofocus: true,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('新增')),
        ],
      ),
    );
    if (ok == true) {
      appState.addCategory(ctrl.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已新增類別')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<AppState>().items;
    final categories = context.watch<AppState>().categories;
    Future<void> showAddSheet() async {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('新增衣服'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddClothingPage()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.category_outlined),
                title: const Text('新增類別'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _showAddCategoryDialog(context);
                },
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const SizedBox.shrink()),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
              children: [
                _MagazineHero(
                  title: '打造你的智慧衣櫃',
                  onAdd: showAddSheet,
                  onViewAll: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AllClothingPage()),
                    );
                  },
                  onViewCategories: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const CategoryListPage()),
                    );
                  },
                ),
                const SizedBox(height: 8),
                const _SectionHeader(
                  title: '衣櫥概覽',
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _HeroStat(
                      label: '衣服件數',
                      value: '${items.length} 件',
                      icon: Icons.checkroom,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AllClothingPage(),
                          ),
                        );
                      },
                    ),
                    _HeroStat(
                      label: '類別數量',
                      value: '${categories.length} 類',
                      icon: Icons.category,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CategoryListPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const ClosetSearchSection(),
                _SectionHeader(
                  title: '我的單品',
                  subtitle: items.isEmpty ? '尚未新增' : '最近更新',
                ),
                if (items.isEmpty)
                  const _EmptyState(
                    icon: Icons.auto_awesome,
                    title: '目前還沒有衣服',
                    subtitle: '先新增幾件，建立你的專屬衣櫃。',
                    illustration: _WardrobeIllustration(),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _ClothingGridCard(
                        item: item,
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => EditClothingPage(item: item)));
                        },
                        onShare: () => _showShareSheet(context, item),
                        onDelete: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('刪除衣物'),
                              content: const Text('確定要刪除這件衣物嗎？此動作會刪除儲存在本機的照片。'),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('取消')),
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('刪除',
                                        style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                          if (ok == true) {
                            context.read<AppState>().removeItem(item.id);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AllClothingPage extends StatelessWidget {
  const AllClothingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<AppState>().items;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('全部衣物'),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _SectionHeader(
                  title: '衣櫃總覽',
                  subtitle: '共 ${items.length} 件',
                ),
                if (items.isEmpty)
                  const _EmptyState(
                    icon: Icons.auto_awesome,
                    title: '目前沒有衣物',
                    subtitle: '先新增幾件衣服，建立你的衣櫃。',
                    illustration: _WardrobeIllustration(),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _ClothingGridCard(
                        item: item,
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => EditClothingPage(item: item)));
                        },
                        onShare: () => _showShareSheet(context, item),
                        onDelete: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('刪除衣物'),
                              content:
                                  const Text('確定要刪除這件衣物嗎？此動作無法復原。'),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('取消')),
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('刪除',
                                        style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                          if (ok == true) {
                            context.read<AppState>().removeItem(item.id);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CategoryListPage extends StatelessWidget {
  const CategoryListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<AppState>().items;
    final categories = context.watch<AppState>().categories;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('衣物類別'),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _SectionHeader(
                  title: '分類總覽',
                  subtitle: '共 ${categories.length} 類',
                ),
                ...categories.map((category) {
                  final count = items
                      .where((item) => item.category == category)
                      .length;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0x1A6D1F2A),
                        child: Icon(category.icon, color: const Color(0xFF6D1F2A)),
                      ),
                      title: Text(category.label),
                      subtitle: Text('$count 件'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('刪除類別'),
                                  content: Text(
                                    count == 0
                                        ? '確定要刪除此類別嗎？'
                                        : '此類別有 $count 件衣物，刪除後會一併移除。',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('取消'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text(
                                        '刪除',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                context.read<AppState>().removeCategory(category);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('已刪除類別')),
                                  );
                                }
                              }
                            },
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) =>
                                CategoryClothingPage(category: category)));
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CategoryClothingPage extends StatefulWidget {
  final ClothingCategory category;

  const CategoryClothingPage({super.key, required this.category});

  @override
  State<CategoryClothingPage> createState() => _CategoryClothingPageState();
}

class _CategoryClothingPageState extends State<CategoryClothingPage> {
  final TextEditingController _tagCtrl = TextEditingController();
  String? _selectedTag;

  @override
  void dispose() {
    _tagCtrl.dispose();
    super.dispose();
  }

  void _addTag(BuildContext context) {
    final value = _tagCtrl.text.trim();
    if (value.isEmpty) return;
    context.read<AppState>().addCategoryTag(widget.category.id, value);
    _tagCtrl.clear();
    FocusScope.of(context).unfocus();
  }

  bool _matchesTag(ClothingItem item, String tag) {
    final lower = tag.toLowerCase();
    return item.tags.any((t) => t.toLowerCase() == lower);
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final allItems = appState.items
        .where((item) => item.category == widget.category)
        .toList();
    final tags = appState.categoryTags(widget.category.id).toList();
    final filteredItems = _selectedTag == null
        ? allItems
        : allItems.where((item) => _matchesTag(item, _selectedTag!)).toList();
    final countText = _selectedTag == null
        ? '共${allItems.length} 件'
        : '共${filteredItems.length} 件（篩選自${allItems.length} 件）';

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(widget.category.label),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _SectionHeader(
                  title: '類別衣物',
                  subtitle: countText,
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '類別標籤',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        if (tags.isEmpty)
                          const Text(
                            '尚未建立標籤，可新增如：黑色、紅色、碎花。',
                            style: TextStyle(color: Color(0xFF6C6C6C)),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('全部'),
                                selected: _selectedTag == null,
                                onSelected: (_) =>
                                    setState(() => _selectedTag = null),
                              ),
                              ...tags.map(
                                (tag) => InputChip(
                                  label: Text(tag),
                                  selected: _selectedTag == tag,
                                  onSelected: (_) =>
                                      setState(() => _selectedTag = tag),
                                  onDeleted: () {
                                    context
                                        .read<AppState>()
                                        .removeCategoryTag(
                                            widget.category.id, tag);
                                    if (_selectedTag == tag) {
                                      setState(() => _selectedTag = null);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _tagCtrl,
                                decoration: const InputDecoration(
                                  labelText: '新增標籤',
                                  hintText: '例如：黑色 / 碎花',
                                ),
                                onSubmitted: (_) => _addTag(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () => _addTag(context),
                              child: const Text('加入'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (filteredItems.isEmpty)
                  _selectedTag == null
                      ? const _EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: '此類別尚無衣物',
                          subtitle: '從衣櫃新增衣物後再來看看。',
                          illustration: _WardrobeIllustration(),
                        )
                      : const _EmptyState(
                          icon: Icons.filter_alt_outlined,
                          title: '此標籤尚無衣物',
                          subtitle: '取消篩選可查看全部衣物。',
                          illustration: _WardrobeIllustration(),
                        )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = filteredItems[index];
                      return _ClothingGridCard(
                        item: item,
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => EditClothingPage(item: item)));
                        },
                        onShare: () => _showShareSheet(context, item),
                        onDelete: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('刪除衣物'),
                              content:
                                  const Text('確定要刪除此件衣物？此動作無法復原。'),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('取消')),
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('刪除',
                                        style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                          if (ok == true) {
                            context.read<AppState>().removeItem(item.id);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegacyCategoryClothingPage extends StatelessWidget {
  final ClothingCategory category;

  const _LegacyCategoryClothingPage({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    final items = context
        .watch<AppState>()
        .items
        .where((item) => item.category == category)
        .toList();
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(category.label),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _SectionHeader(
                  title: '類別衣物',
                  subtitle: '共 ${items.length} 件',
                ),
                if (items.isEmpty)
                  const _EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: '此類別尚無衣物',
                    subtitle: '從衣櫃新增衣物後再回來看看。',
                    illustration: _WardrobeIllustration(),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _ClothingGridCard(
                        item: item,
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => EditClothingPage(item: item)));
                        },
                        onShare: () => _showShareSheet(context, item),
                        onDelete: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('刪除衣物'),
                              content:
                                  const Text('確定要刪除這件衣物嗎？此動作無法復原。'),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('取消')),
                                TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('刪除',
                                        style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                          if (ok == true) {
                            context.read<AppState>().removeItem(item.id);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SocialHubPage extends StatelessWidget {
  const SocialHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppState>().me;
    final auth = context.read<AuthService>();
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('帳號'),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _avatarCircle(
                              profile.avatarPath,
                              profile.name,
                              size: 64,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          profile.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: '編輯帳號',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () async {
                                          await Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const AccountEditPage(),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                  Text(
                                    profile.wardrobeName,
                                    style: const TextStyle(
                                      color: Color(0xFF6C6C6C),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F2EC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFE7DED3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.badge_outlined,
                                size: 16,
                                color: Color(0xFF6D1F2A),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '帳號 ID',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF6C6C6C),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      profile.id,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.4,
                                        color: Color(0xFF3A302B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                height: 36,
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.only(left: 8),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: Color(0xFFE7DED3),
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    _IconPillButton(
                                      tooltip: '複製 ID',
                                      icon: Icons.copy_rounded,
                                      onTap: () async {
                                        await Clipboard.setData(
                                          ClipboardData(text: profile.id),
                                        );
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text('已複製帳號 ID'),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    _IconPillButton(
                                      tooltip: '分享 ID',
                                      icon: Icons.share_outlined,
                                      onTap: () async {
                                        await Share.share(
                                          '我的帳號 ID：${profile.id}',
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const _SectionHeader(title: '設定'),
                Card(
                  child: Column(
                    children: [
                      _AccountMenuTile(
                        icon: Icons.mail_outline,
                        title: '訊息',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MessagesPage(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 0),
                      _AccountMenuTile(
                        icon: Icons.lock_outline,
                        title: '衣櫃權限設定',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const WardrobeShareSettingsPage(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 0),
                      _AccountMenuTile(
                        icon: Icons.people_outline,
                        title: '好友列表',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const FriendsListPage(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 0),
                      _AccountMenuTile(
                        icon: Icons.notifications_outlined,
                        title: '提醒設定',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AppSettingsPage(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.logout, color: Colors.redAccent),
                    title: const Text(
                      '登出',
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('登出'),
                          content: const Text('確定要登出嗎？'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('取消'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text(
                                '登出',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      try {
                        await auth.signOut();
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('登出失敗：$e')),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AccountEditPage extends StatefulWidget {
  const AccountEditPage({super.key});

  @override
  State<AccountEditPage> createState() => _AccountEditPageState();
}

class _AccountEditPageState extends State<AccountEditPage> {
  final _nameCtrl = TextEditingController();
  final _wardrobeCtrl = TextEditingController();
  final _igCtrl = TextEditingController();
  final _fbCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final profile = context.read<AppState>().me;
    _nameCtrl.text = profile.name;
    _wardrobeCtrl.text = profile.wardrobeName;
    _igCtrl.text = profile.instagramUrl ?? '';
    _fbCtrl.text = profile.facebookUrl ?? '';
    _initialized = true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _wardrobeCtrl.dispose();
    _igCtrl.dispose();
    _fbCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final result = await _picker.pickImage(source: ImageSource.gallery);
    if (result == null) return;
    final bytes = await result.readAsBytes();
    final appDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory('${appDir.path}/profile_images');
    if (!await imagesDir.exists()) await imagesDir.create(recursive: true);
    final parts = result.path.split('.');
    final ext = parts.isNotEmpty ? parts.last : 'jpg';
    final filename = 'me_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final saved = File('${imagesDir.path}/$filename');
    await saved.writeAsBytes(bytes);
    if (!mounted) return;
    context.read<AppState>().updateProfile(avatarPath: saved.path);
  }

  void _updateProfile() {
    final name = _nameCtrl.text.trim();
    final wardrobeName = _wardrobeCtrl.text.trim();
    final instagramUrl = _igCtrl.text.trim();
    final facebookUrl = _fbCtrl.text.trim();
    context.read<AppState>().updateProfile(
          name: name.isEmpty ? '使用者' : name,
          wardrobeName: wardrobeName.isEmpty ? '我的衣櫃' : wardrobeName,
          instagramUrl: instagramUrl.isEmpty ? null : instagramUrl,
          facebookUrl: facebookUrl.isEmpty ? null : facebookUrl,
        );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppState>().me;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('編輯帳號')),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(40),
                            onTap: _pickAvatar,
                            child: _avatarCircle(
                              profile.avatarPath,
                              profile.name,
                              size: 72,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(labelText: '帳號名稱'),
                          onChanged: (_) => _updateProfile(),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _wardrobeCtrl,
                          decoration: const InputDecoration(labelText: '衣櫃名稱'),
                          onChanged: (_) => _updateProfile(),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _igCtrl,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(labelText: 'IG 連結'),
                          onChanged: (_) => _updateProfile(),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _fbCtrl,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(labelText: 'FB 連結'),
                          onChanged: (_) => _updateProfile(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WardrobeShareSettingsPage extends StatelessWidget {
  const WardrobeShareSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final categories = appState.categories;
    final items = appState.items;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('衣櫃權限設定')),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                const _SectionHeader(title: '分享權限'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '類別權限',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        ...categories.map((category) {
                          final level = appState.categoryVisibility(category.id);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Expanded(child: Text(category.label)),
                                _ShareLevelDropdown(
                                  value: level,
                                  onChanged: (v) {
                                    appState.setCategoryVisibility(
                                        category.id, v);
                                  },
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '衣物權限',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        ...items.map((item) {
                          final level = appState.itemVisibility(item.id);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                _ShareLevelDropdown(
                                  value: level,
                                  onChanged: (v) {
                                    appState.setItemVisibility(item.id, v);
                                  },
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FriendsListPage extends StatelessWidget {
  const FriendsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('好友列表')),
      body: Stack(
        children: [
          const AppBackground(),
          const SafeArea(child: _FriendsTab()),
        ],
      ),
    );
  }
}

class AppSettingsPage extends StatelessWidget {
  const AppSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('提醒設定')),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: appState.dailyReminder,
                        title: const Text('每日整理提醒'),
                        subtitle: const Text('固定時間提醒你整理衣櫃'),
                        onChanged: (v) {
                          appState.updateReminderSettings(dailyReminder: v);
                        },
                      ),
                      const Divider(height: 0),
                      SwitchListTile(
                        value: appState.weatherReminder,
                        title: const Text('天氣穿搭提醒'),
                        subtitle: const Text('天氣變化時提醒調整穿搭'),
                        onChanged: (v) {
                          appState.updateReminderSettings(weatherReminder: v);
                        },
                      ),
                      const Divider(height: 0),
                      SwitchListTile(
                        value: appState.wardrobeReminder,
                        title: const Text('新單品提醒'),
                        subtitle: const Text('提醒你補充或更新衣櫃'),
                        onChanged: (v) {
                          appState.updateReminderSettings(wardrobeReminder: v);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('訊息')),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: const [
                _EmptyState(
                  icon: Icons.mail_outline,
                  title: '尚無訊息',
                  subtitle: '當有人傳訊息時，會顯示在這裡。',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _AccountMenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _IconPillButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _IconPillButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF4F0EA),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7DED3)),
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF6D1F2A)),
          ),
        ),
      ),
    );
  }
}

class _FriendsTab extends StatelessWidget {
  const _FriendsTab();

  Future<void> _showAddFriendDialog(BuildContext context) async {
    final idCtrl = TextEditingController();
    var level = 2;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: const Text('新增好友'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: idCtrl,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '好友帳號 ID',
                    hintText: '貼上對方的帳號 ID',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: level,
                  decoration: const InputDecoration(labelText: '分享權限'),
                  items: const [1, 2, 3]
                      .map((v) => DropdownMenuItem(
                            value: v,
                            child: Text(_shareLevelLabel(v)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setLocalState(() => level = v);
                  },
                ),
                const SizedBox(height: 10),
                const Text(
                  '送出邀請後，對方確認才會成為好友。',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6C6C6C)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('新增'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final friendId = idCtrl.text.trim();
      if (friendId.isEmpty) return;
      final auth = context.read<AuthService>();
      final me = context.read<AppState>().me;
      if (auth.currentUser != null && auth.currentUser!.uid == friendId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('不能新增自己為好友')),
        );
        return;
      }
      try {
        await context
            .read<SocialService>()
            .sendFriendRequest(
              toUid: friendId,
              level: level,
              fromName: me.name,
              fromWardrobeName: me.wardrobeName,
            );
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已送出好友邀請')),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('送出失敗：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final social = context.read<SocialService>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '好友列表',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _showAddFriendDialog(context),
              icon: const Icon(Icons.person_add),
              label: const Text('新增好友'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StreamBuilder(
          stream: social.incomingRequests(),
          builder: (context,
              AsyncSnapshot<dynamic> snapshot) {
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return const SizedBox.shrink();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeader(title: '待確認邀請'),
                ...docs.map<Widget>((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final fromUid = (data['fromUid'] ?? '').toString();
                  final fromName = (data['fromName'] ?? '').toString();
                  final level = (data['level'] ?? 3) as int;
                  final label = fromName.isEmpty ? fromUid : fromName;
                  return Card(
                    child: ListTile(
                      title: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle:
                          Text('ID：$fromUid · 權限：${_shareLevelLabel(level)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () async {
                              await social.acceptFriendRequest(
                                requestId: doc.id,
                              );
                            },
                            child: const Text('接受'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await social.rejectFriendRequest(
                                requestId: doc.id,
                              );
                            },
                            child: const Text(
                              '拒絕',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
        StreamBuilder(
          stream: social.outgoingRequests(),
          builder: (context,
              AsyncSnapshot<dynamic> snapshot) {
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return const SizedBox.shrink();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeader(title: '等待確認'),
                ...docs.map<Widget>((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final toUid = (data['toUid'] ?? '').toString();
                  final toName = (data['toName'] ?? '').toString();
                  final level = (data['level'] ?? 3) as int;
                  final label = toName.isEmpty ? toUid : toName;
                  return Card(
                    child: ListTile(
                      title: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'ID：$toUid · 權限：${_shareLevelLabel(level)} · 等待對方確認',
                      ),
                      trailing: TextButton(
                        onPressed: () async {
                          await social.cancelFriendRequest(
                            requestId: doc.id,
                          );
                        },
                        child: const Text(
                          '取消',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ),
                  );
                }).toList(),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
        StreamBuilder(
          stream: social.friends(),
          builder: (context,
              AsyncSnapshot<dynamic> snapshot) {
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return const _EmptyState(
                icon: Icons.people_outline,
                title: '尚未新增好友',
                subtitle: '新增好友後即可分享衣櫃。',
              );
            }
            return Column(
              children: docs.map<Widget>((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final friendUid = (data['uid'] ?? doc.id).toString();
                final friendName = (data['name'] ?? '').toString();
                final friendLabel = friendName.isEmpty ? friendUid : friendName;
                final level = (data['level'] ?? 3) as int;
                final shared = (data['shared'] ?? false) as bool;
                return Card(
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: _avatarCircle(null, friendLabel),
                    title: Text(
                      friendLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text('ID：$friendUid · ${shared ? '分享中 · ${_shareLevelLabel(level)}' : '未分享'}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('刪除好友'),
                                content: const Text('確定要刪除這位好友嗎？'),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('取消'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text(
                                      '刪除',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await social.removeFriend(friendUid: friendUid);
                            }
                          },
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              FriendDetailPage(friendId: friendUid),
                        ),
                      );
                    },
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class FriendDetailPage extends StatefulWidget {
  final String friendId;

  const FriendDetailPage({super.key, required this.friendId});

  @override
  State<FriendDetailPage> createState() => _FriendDetailPageState();
}

class _FriendDetailPageState extends State<FriendDetailPage> {
  final ImagePicker _picker = ImagePicker();
  final _nameCtrl = TextEditingController();
  final _wardrobeCtrl = TextEditingController();
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final friend = _getFriend(context);
    if (friend != null) {
      _nameCtrl.text = friend.profile.name;
      _wardrobeCtrl.text = friend.profile.wardrobeName;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _wardrobeCtrl.dispose();
    super.dispose();
  }

  Friend? _getFriend(BuildContext context) {
    for (final friend in context.read<AppState>().friends) {
      if (friend.profile.id == widget.friendId) return friend;
    }
    return null;
  }

  Future<void> _pickAvatar(Friend friend) async {
    final result = await _picker.pickImage(source: ImageSource.gallery);
    if (result == null) return;
    final bytes = await result.readAsBytes();
    final appDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory('${appDir.path}/friend_images');
    if (!await imagesDir.exists()) await imagesDir.create(recursive: true);
    final parts = result.path.split('.');
    final ext = parts.isNotEmpty ? parts.last : 'jpg';
    final filename = 'friend_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final saved = File('${imagesDir.path}/$filename');
    await saved.writeAsBytes(bytes);
    if (!mounted) return;
    context.read<AppState>().updateFriend(
          friend.copyWith(
            profile: friend.profile.copyWith(avatarPath: saved.path),
          ),
        );
  }

  void _saveFriendProfile(Friend friend) {
    final name = _nameCtrl.text.trim().isEmpty
        ? friend.profile.name
        : _nameCtrl.text.trim();
    final wardrobe = _wardrobeCtrl.text.trim().isEmpty
        ? friend.profile.wardrobeName
        : _wardrobeCtrl.text.trim();
    context.read<AppState>().updateFriend(
          friend.copyWith(
            profile: friend.profile.copyWith(
              name: name,
              wardrobeName: wardrobe,
            ),
          ),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已更新好友資料')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final categories = appState.categories;
    final items = appState.items;
    final social = context.read<SocialService>();

    FriendShare shareFromData(Map<String, dynamic> data) {
      final shared = (data['shared'] ?? false) as bool;
      final level = (data['level'] ?? 3) as int;
      final hiddenCategories =
          List<String>.from(data['hiddenCategoryIds'] ?? const <String>[]);
      final hiddenItems =
          List<String>.from(data['hiddenItemIds'] ?? const <String>[]);
      return FriendShare(
        shared: shared,
        level: ShareLevelExt.fromRank(level),
        hiddenCategoryIds: hiddenCategories.toSet(),
        hiddenItemIds: hiddenItems.toSet(),
      );
    }

    Future<void> updateShare(FriendShare share) async {
      await social.updateShareSettings(
        friendUid: widget.friendId,
        shared: share.shared,
        level: share.level.rank,
        hiddenCategoryIds: share.hiddenCategoryIds.toList(),
        hiddenItemIds: share.hiddenItemIds.toList(),
      );
    }

    return StreamBuilder(
      stream: social.friendDoc(widget.friendId),
      builder: (context, AsyncSnapshot<dynamic> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!snapshot.hasData || !(snapshot.data?.exists ?? false)) {
          return const Scaffold(
            body: Center(child: Text('找不到此好友')),
          );
        }
        final data = snapshot.data.data() as Map<String, dynamic>;
        final name = (data['name'] ?? '').toString();
        final wardrobeName = (data['wardrobeName'] ?? '').toString();
        final share = shareFromData(data);
        final friend = Friend(
          profile: FriendProfile(
            id: widget.friendId,
            name: name.isEmpty ? widget.friendId : name,
            wardrobeName: wardrobeName.isEmpty
                ? '${widget.friendId} 的衣櫃'
                : wardrobeName,
          ),
          share: share,
        );

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            title: const Text('好友詳情'),
          ),
          body: Stack(
            children: [
              const AppBackground(),
              SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            _avatarCircle(null, widget.friendId, size: 64),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '好友 ID',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF6C6C6C),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.friendId,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const _SectionHeader(title: '分享設定'),
                    Card(
                      child: Column(
                        children: [
                          SwitchListTile(
                            value: friend.share.shared,
                            onChanged: (value) async {
                              await updateShare(
                                friend.share.copyWith(shared: value),
                              );
                            },
                            title: const Text('分享衣櫃'),
                          ),
                          ListTile(
                            title: const Text('好友權限'),
                            subtitle: Text(friend.share.level.label),
                            trailing: _ShareLevelDropdown(
                              value: friend.share.level.rank,
                              onChanged: (v) async {
                                await updateShare(
                                  friend.share.copyWith(
                                    level: ShareLevelExt.fromRank(v),
                                  ),
                                );
                              },
                            ),
                          ),
                          ExpansionTile(
                            title: const Text('隱藏類別'),
                            children: categories.map((category) {
                              final hidden = friend.share.hiddenCategoryIds
                                  .contains(category.id);
                              return CheckboxListTile(
                                value: hidden,
                                title: Text(category.label),
                                onChanged: (v) async {
                                  final nextHidden = Set<String>.from(
                                      friend.share.hiddenCategoryIds);
                                  if (v == true) {
                                    nextHidden.add(category.id);
                                  } else {
                                    nextHidden.remove(category.id);
                                  }
                                  await updateShare(
                                    friend.share.copyWith(
                                      hiddenCategoryIds: nextHidden,
                                    ),
                                  );
                                },
                              );
                            }).toList(),
                          ),
                          ExpansionTile(
                            title: const Text('隱藏衣物'),
                            children: items.map((item) {
                              final hidden =
                                  friend.share.hiddenItemIds.contains(item.id);
                              return CheckboxListTile(
                                value: hidden,
                                title: Text(item.name),
                                subtitle: Text(item.category.label),
                                onChanged: (v) async {
                                  final nextHidden = Set<String>.from(
                                      friend.share.hiddenItemIds);
                                  if (v == true) {
                                    nextHidden.add(item.id);
                                  } else {
                                    nextHidden.remove(item.id);
                                  }
                                  await updateShare(
                                    friend.share.copyWith(
                                      hiddenItemIds: nextHidden,
                                    ),
                                  );
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: friend.share.shared
                          ? () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => FriendWardrobePage(
                                    friendId: widget.friendId,
                                  ),
                                ),
                              );
                            }
                          : null,
                      icon: const Icon(Icons.visibility),
                      label: const Text('查看好友衣櫃'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class FriendWardrobePageLegacy extends StatelessWidget {
  final String friendId;

  const FriendWardrobePageLegacy({super.key, required this.friendId});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final friend = appState.friends.firstWhere(
      (f) => f.profile.id == friendId,
      orElse: () => const Friend(
        profile: FriendProfile(id: 'none', name: '', wardrobeName: ''),
        share: FriendShare(shared: false, level: ShareLevel.level3),
      ),
    );
    if (friend.profile.id == 'none') {
      return const Scaffold(
        body: Center(child: Text('找不到此好友')),
      );
    }

    if (!friend.share.shared) {
      return Scaffold(
        appBar: AppBar(title: Text(friend.profile.name)),
        body: const Center(child: Text('對方尚未分享衣櫃')),
      );
    }

    final categories = appState.visibleCategoriesForFriend(friend);
    final items = appState.visibleItemsForFriend(friend);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(friend.profile.wardrobeName),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _SectionHeader(
                  title: '${friend.profile.name} 的衣櫃',
                  subtitle: '可見內容',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '可見類別',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: categories
                              .map((c) => Chip(label: Text(c.label)))
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _SectionHeader(
                  title: '可見衣物',
                  subtitle: '共 ${items.length} 件',
                ),
                if (items.isEmpty)
                  const _EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: '目前沒有可見衣物',
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _SharedClothingCard(item: item);
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FriendWardrobePage extends StatelessWidget {
  final String friendId;

  const FriendWardrobePage({super.key, required this.friendId});

  FriendShare _shareFromData(Map<String, dynamic> data) {
    final shared = (data['shared'] ?? false) as bool;
    final level = (data['level'] ?? 3) as int;
    final hiddenCategories =
        List<String>.from(data['hiddenCategoryIds'] ?? const <String>[]);
    final hiddenItems =
        List<String>.from(data['hiddenItemIds'] ?? const <String>[]);
    return FriendShare(
      shared: shared,
      level: ShareLevelExt.fromRank(level),
      hiddenCategoryIds: hiddenCategories.toSet(),
      hiddenItemIds: hiddenItems.toSet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final social = context.read<SocialService>();

    return StreamBuilder(
      stream: social.friendDoc(friendId),
      builder: (context, AsyncSnapshot<dynamic> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!snapshot.hasData || !(snapshot.data?.exists ?? false)) {
          return const Scaffold(
            body: Center(child: Text('找不到此好友')),
          );
        }
        final data = snapshot.data.data() as Map<String, dynamic>;
        final name = (data['name'] ?? '').toString();
        final wardrobeName = (data['wardrobeName'] ?? '').toString();
        final share = _shareFromData(data);
        final friend = Friend(
          profile: FriendProfile(
            id: friendId,
            name: name.isEmpty ? friendId : name,
            wardrobeName:
                wardrobeName.isEmpty ? '$friendId 的衣櫃' : wardrobeName,
          ),
          share: share,
        );

        if (!friend.share.shared) {
          return Scaffold(
            appBar: AppBar(title: Text(friend.profile.name)),
            body: const Center(child: Text('對方尚未分享衣櫃')),
          );
        }

        final categories = appState.visibleCategoriesForFriend(friend);
        final items = appState.visibleItemsForFriend(friend);

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            title: Text(friend.profile.wardrobeName),
          ),
          body: Stack(
            children: [
              const AppBackground(),
              SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _SectionHeader(
                      title: '${friend.profile.name} 的衣櫃',
                      subtitle: '可見內容',
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '可見類別',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: categories
                                  .map((c) => Chip(label: Text(c.label)))
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _SectionHeader(
                      title: '可見衣物',
                      subtitle: '共 ${items.length} 件',
                    ),
                    if (items.isEmpty)
                      const _EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: '暫無可見衣物',
                        subtitle: '目前沒有可分享的衣物內容。',
                      )
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.74,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return _SharedClothingCard(item: item);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SharedClothingCard extends StatelessWidget {
  final ClothingItem item;

  const _SharedClothingCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: item.primaryImagePath != null
                    ? _fileImagePreview(
                        item.primaryImagePath,
                        width: double.infinity,
                        height: double.infinity,
                        fallbackIcon: item.category.icon,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: const Color(0xFFF4F0EA),
                        child: Center(
                          child: Icon(
                            item.category.icon,
                            color: const Color(0xFF6D1F2A),
                            size: 30,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              item.category.label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6C6C6C)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareLevelDropdown extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const _ShareLevelDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButton<int>(
      value: value,
      items: const [1, 2, 3]
          .map((level) => DropdownMenuItem(
                value: level,
                child: Text(_shareLevelLabel(level)),
              ))
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

class AddClothingPage extends StatefulWidget {
  const AddClothingPage({super.key});

  @override
  State<AddClothingPage> createState() => _AddClothingPageState();
}

class _AddClothingPageState extends State<AddClothingPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _colorCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  ClothingCategory _category = ClothingCategory.top;
  int _warmth = 3;
  bool _waterResistant = false;
  bool _removeBackground = false;
  bool _imageProcessing = false;
  static const int _maxImages = 5;
  final List<String> _imagePaths = [];

  final ImagePicker _picker = ImagePicker();

  Future<String?> _applyBackgroundRemoval(String path) async {
    final remover = BackgroundRemovalService();
    final removed = await remover.removeBackgroundToFile(path);
    await remover.close();
    return removed;
  }

  Future<void> _pickImage() async {
    if (_imagePaths.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('最多只能新增 5 張圖片')),
      );
      return;
    }
    final result = await _picker.pickImage(source: ImageSource.gallery);
    if (result != null) {
      setState(() => _imageProcessing = true);
      try {
        final bytes = await result.readAsBytes();
        final appDir = await getApplicationDocumentsDirectory();
        final imagesDir = Directory('${appDir.path}/clothing_images');
        if (!await imagesDir.exists()) await imagesDir.create(recursive: true);
        final parts = result.path.split('.');
        final ext = parts.isNotEmpty ? parts.last : 'jpg';
        final filename = '${DateTime.now().millisecondsSinceEpoch}.$ext';
        final saved = File('${imagesDir.path}/$filename');
        await saved.writeAsBytes(bytes);
        var nextPath = saved.path;
        if (_removeBackground) {
          final removedPath = await _applyBackgroundRemoval(saved.path);
          if (removedPath != null) {
            try {
              if (saved.existsSync()) saved.deleteSync();
            } catch (_) {}
            nextPath = removedPath;
          } else if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('未偵測到人像，保留原圖')),
            );
          }
        }
        setState(() => _imagePaths.add(nextPath));
      } catch (e) {
        // 若複製失敗，退回使用原始路徑
        setState(() {
          _imagePaths.add(result.path);
        });
      } finally {
        if (mounted) {
          setState(() => _imageProcessing = false);
        }
      }
    }
  }

  void _removeImageAt(int index) {
    final path = _imagePaths[index];
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
    setState(() => _imagePaths.removeAt(index));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _colorCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<AppState>().categories;
    final availableCategories = categories.contains(_category)
        ? categories
        : [...categories, _category];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('新增衣服'),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            '建立新單品',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text('補充細節，建立完整的衣櫃檔案。'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '衣服名稱',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? '請輸入名稱' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ClothingCategory>(
                    value: _category,
                    decoration: const InputDecoration(labelText: '類別'),
                    items: categories
                        .map((c) =>
                            DropdownMenuItem(value: c, child: Text(c.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _category = v);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _colorCtrl,
                    decoration: const InputDecoration(
                      labelText: '顏色 / 花紋備註',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _tagsCtrl,
                    decoration: const InputDecoration(
                      labelText: '標籤（用逗號分隔，例如：夏天, 正式, 上班）',
                    ),
                  ),
                  if (_imagePaths.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _imagePaths.length; i++)
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: _fileImagePreview(
                                  _imagePaths[i],
                                  width: 72,
                                  height: 72,
                                  fallbackIcon: _category.icon,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                right: -6,
                                top: -6,
                                child: IconButton(
                                  onPressed: _imageProcessing
                                      ? null
                                      : () => _removeImageAt(i),
                                  icon: const Icon(Icons.cancel, size: 18),
                                  padding: EdgeInsets.zero,
                                  constraints:
                                      const BoxConstraints.tightFor(
                                          width: 24, height: 24),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Text('保暖程度'),
                      Expanded(
                        child: Slider(
                          value: _warmth.toDouble(),
                          divisions: 4,
                          min: 1,
                          max: 5,
                          label: '$_warmth',
                          onChanged: (v) {
                            setState(() => _warmth = v.round());
                          },
                        ),
                      ),
                    ],
                  ),
                  CheckboxListTile(
                    value: _removeBackground,
                    onChanged: _imageProcessing
                        ? null
                        : (v) =>
                            setState(() => _removeBackground = v ?? false),
                    title: const Text('照片去背'),
                    subtitle: const Text('僅偵測到人像時才會去背'),
                  ),
                  SwitchListTile(
                    value: _waterResistant,
                    onChanged: (v) => setState(() => _waterResistant = v),
                    title: const Text('防潑水 / 防雨'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: _imageProcessing ? null : _pickImage,
                        icon: const Icon(Icons.image),
                        label: const Text('選擇照片'),
                      ),
                      const SizedBox(width: 12),
                      if (_imagePaths.isNotEmpty)
                        Expanded(
                          child: Text(
                            '${_imagePaths.length}/$_maxImages',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () {
                      if (!_formKey.currentState!.validate()) return;
                      final tags = _tagsCtrl.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();

                      final item = ClothingItem(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        name: _nameCtrl.text.trim(),
                        category: _category,
                        colorNote: _colorCtrl.text.trim().isEmpty
                            ? null
                            : _colorCtrl.text.trim(),
                        tags: tags,
                        warmthLevel: _warmth,
                        isWaterResistant: _waterResistant,
                        imagePaths: List<String>.from(_imagePaths),
                      );

                      context.read<AppState>().addItem(item);
                      Navigator.of(context).pop();
                    },
                    child: const Text('儲存'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EditClothingPage extends StatefulWidget {
  final ClothingItem item;

  const EditClothingPage({super.key, required this.item});

  @override
  State<EditClothingPage> createState() => _EditClothingPageState();
}

class _EditClothingPageState extends State<EditClothingPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _colorCtrl;
  late TextEditingController _tagsCtrl;
  late ClothingCategory _category;
  late int _warmth;
  late bool _waterResistant;
  bool _removeBackground = false;
  bool _imageProcessing = false;
  static const int _maxImages = 5;
  final List<String> _imagePaths = [];

  final ImagePicker _picker = ImagePicker();

  Future<String?> _applyBackgroundRemoval(String path) async {
    final remover = BackgroundRemovalService();
    final removed = await remover.removeBackgroundToFile(path);
    await remover.close();
    return removed;
  }

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _nameCtrl = TextEditingController(text: i.name);
    _colorCtrl = TextEditingController(text: i.colorNote ?? '');
    _tagsCtrl = TextEditingController(text: i.tags.join(', '));
    _category = i.category;
    _warmth = i.warmthLevel;
    _waterResistant = i.isWaterResistant;
    _imagePaths.addAll(i.imagePaths);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _colorCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final remaining = _maxImages - _imagePaths.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('最多只能新增 5 張圖片')),
      );
      return;
    }
    final results = await _picker.pickMultiImage();
    if (results.isEmpty) return;
    if (results.length > remaining) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('最多只能新增 5 張圖片')),
      );
    }
    setState(() => _imageProcessing = true);
    try {
      for (final result in results.take(remaining)) {
        try {
          final bytes = await result.readAsBytes();
          final appDir = await getApplicationDocumentsDirectory();
          final imagesDir = Directory('${appDir.path}/clothing_images');
          if (!await imagesDir.exists()) await imagesDir.create(recursive: true);
          final parts = result.path.split('.');
          final ext = parts.isNotEmpty ? parts.last : 'jpg';
          final filename = '${DateTime.now().millisecondsSinceEpoch}.$ext';
          final saved = File('${imagesDir.path}/$filename');
          await saved.writeAsBytes(bytes);
          var nextPath = saved.path;
          if (_removeBackground) {
            final removedPath = await _applyBackgroundRemoval(saved.path);
            if (removedPath != null) {
              try {
                if (saved.existsSync()) saved.deleteSync();
              } catch (_) {}
              nextPath = removedPath;
            } else if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('未偵測到人像，保留原圖')),
              );
            }
          }
          if (mounted) {
            setState(() => _imagePaths.add(nextPath));
          }
        } catch (_) {
          if (mounted) {
            setState(() {
              _imagePaths.add(result.path);
            });
          }
        }
      }
    } finally {
      if (mounted) {
        setState(() => _imageProcessing = false);
      }
    }
  }

  Future<void> _removeImageAt(int index) async {
    if (_imagePaths.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除照片'),
        content: const Text('確定要從此衣物移除並刪除照片檔案嗎？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('移除', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) {
      final path = _imagePaths[index];
      try {
        final f = File(path);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
      setState(() => _imagePaths.removeAt(index));
    }
  }

  Future<void> _deleteItem() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('刪除衣物'),
        content: const Text('確定要刪除此衣物？此動作無法復原。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('刪除', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) {
      context.read<AppState>().removeItem(widget.item.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<AppState>().categories;
    final availableCategories = categories.contains(_category)
        ? categories
        : [...categories, _category];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('編輯衣物'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleteItem,
          )
        ],
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            '更新單品資訊',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text('維持衣櫃資料完整，推薦更精準。'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: '衣服名稱'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? '請輸入名稱' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ClothingCategory>(
                    value: _category,
                    decoration: const InputDecoration(labelText: '類別'),
                    items: availableCategories
                        .map((c) =>
                            DropdownMenuItem(value: c, child: Text(c.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                      controller: _colorCtrl,
                      decoration:
                          const InputDecoration(labelText: '顏色 / 花紋備註')),
                  const SizedBox(height: 12),
                  TextFormField(
                      controller: _tagsCtrl,
                      decoration:
                          const InputDecoration(labelText: '標籤（用逗號分隔）')),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Text('保暖程度'),
                      Expanded(
                        child: Slider(
                            value: _warmth.toDouble(),
                            divisions: 4,
                            min: 1,
                            max: 5,
                            label: '$_warmth',
                            onChanged: (v) =>
                                setState(() => _warmth = v.round())),
                      ),
                    ],
                  ),
                  SwitchListTile(
                      value: _waterResistant,
                      onChanged: (v) => setState(() => _waterResistant = v),
                      title: const Text('防潑水 / 防雨')),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                      value: _removeBackground,
                      onChanged: _imageProcessing
                          ? null
                          : (v) => setState(
                              () => _removeBackground = v ?? false),
                      title: const Text('照片去背'),
                      subtitle: const Text('僅偵測到人像時才會去背')),
                  Row(children: [
                    ElevatedButton.icon(
                        onPressed: _imageProcessing ? null : _pickImage,
                        icon: const Icon(Icons.image),
                        label: const Text('更換照片')),
                    const SizedBox(width: 12),
                    if (_imagePaths.isNotEmpty)
                      ElevatedButton.icon(
                          onPressed: () => _removeImageAt(0),
                          icon: const Icon(Icons.delete),
                          label: const Text('移除照片')),
                  ]),
                  const SizedBox(height: 12),
                  if (_imagePaths.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _imagePaths.length; i++)
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: _fileImagePreview(
                                  _imagePaths[i],
                                  width: 72,
                                  height: 72,
                                  fallbackIcon: _category.icon,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                right: -6,
                                top: -6,
                                child: IconButton(
                                  onPressed: _imageProcessing
                                      ? null
                                      : () => _removeImageAt(i),
                                  icon: const Icon(Icons.cancel, size: 18),
                                  padding: EdgeInsets.zero,
                                  constraints:
                                      const BoxConstraints.tightFor(
                                          width: 24, height: 24),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SizedBox(
                          height: 280,
                          child: PageView.builder(
                            itemCount: _imagePaths.length,
                            itemBuilder: (context, index) => _fileImagePreview(
                              _imagePaths[index],
                              width: double.infinity,
                              height: 280,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () {
                      if (!_formKey.currentState!.validate()) return;
                      final tags = _tagsCtrl.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();
                      final updated = ClothingItem(
                        id: widget.item.id,
                        name: _nameCtrl.text.trim(),
                        category: _category,
                        colorNote: _colorCtrl.text.trim().isEmpty
                            ? null
                            : _colorCtrl.text.trim(),
                        tags: tags,
                        warmthLevel: _warmth,
                        isWaterResistant: _waterResistant,
                        imagePaths: List<String>.from(_imagePaths),
                        createdAt: widget.item.createdAt,
                      );
                      context.read<AppState>().updateItem(updated);
                      Navigator.of(context).pop();
                    },
                    child: const Text('儲存變更'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ClothingDetailPage extends StatelessWidget {
  final ClothingItem item;

  const ClothingDetailPage({super.key, required this.item});

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tagsText = item.tags.isEmpty ? '（無）' : item.tags.join('、');
    final colorText =
        (item.colorNote ?? '').trim().isEmpty ? '（無）' : item.colorNote!;
    final waterText = item.isWaterResistant ? '是' : '否';

    return Scaffold(
      appBar: AppBar(title: Text(item.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (item.imagePaths.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                height: 280,
                child: PageView.builder(
                  itemCount: item.imagePaths.length,
                  itemBuilder: (context, index) => _fileImagePreview(
                    item.imagePaths[index],
                    width: double.infinity,
                    height: 280,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            )
          else
            Center(
              child: CircleAvatar(
                radius: 48,
                child: Icon(item.category.icon, size: 40),
              ),
            ),
          const SizedBox(height: 16),
          _buildInfoRow('類別', item.category.label),
          _buildInfoRow('顏色 / 花紋', colorText),
          _buildInfoRow('標籤', tagsText),
          _buildInfoRow('保暖程度', '${item.warmthLevel}/5'),
          _buildInfoRow('防潑水 / 防雨', waterText),
        ],
      ),
    );
  }
}

class ClosetSearchSection extends StatefulWidget {
  const ClosetSearchSection({super.key});

  @override
  State<ClosetSearchSection> createState() => _ClosetSearchSectionState();
}

class _ClosetSearchSectionState extends State<ClosetSearchSection> {
  final _keywordCtrl = TextEditingController();
  String? _pickedImagePath;
  List<ClothingItem> _imageResults = const [];
  bool _imageSearching = false;
  String? _imageError;
  bool _keywordSearched = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _keywordCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectSearchImageSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('用相機拍照'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('從相簿選擇'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) {
      await _pickSearchImage(source);
    }
  }

  Future<void> _pickSearchImage(ImageSource source) async {
    final result = await _picker.pickImage(source: source);
    if (result == null) return;

    setState(() {
      _pickedImagePath = result.path;
      _imageResults = const [];
      _imageError = null;
    });
    await _runImageSearch(result.path);
  }

  Future<void> _runImageSearch(String path) async {
    setState(() {
      _imageSearching = true;
      _imageError = null;
    });
    try {
      final results = await context
          .read<AppState>()
          .searchByImage(path, limit: 8, minScore: 0.72);
      if (!mounted) return;
      setState(() {
        _imageResults = results;
        _imageSearching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _imageSearching = false;
        _imageError = '圖片分析失敗，請換一張再試。';
      });
    }
  }

  void _runKeywordSearch() {
    setState(() {
      _keywordSearched = true;
    });
  }

  void _clearAllSearch() {
    _keywordCtrl.clear();
    setState(() {
      _keywordSearched = false;
      _pickedImagePath = null;
      _imageResults = const [];
      _imageError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final keyword = _keywordCtrl.text;
    final results = _keywordSearched
        ? appState.searchByKeyword(keyword)
        : const <ClothingItem>[];
    final hasImageQuery = _pickedImagePath != null;
    final hasAnySearch = _keywordSearched || hasImageQuery;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: '搜尋衣服',
          subtitle: '關鍵字或圖片',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _keywordCtrl,
                        decoration: InputDecoration(
                          labelText: '關鍵字搜尋',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: '清除關鍵字',
                            onPressed: () {
                              _keywordCtrl.clear();
                              setState(() {
                                _keywordSearched = false;
                              });
                            },
                          ),
                          suffixIconConstraints: const BoxConstraints(
                            minHeight: 32,
                            minWidth: 32,
                          ),
                        ),
                        onSubmitted: (_) => _runKeywordSearch(),
                        onChanged: (_) {
                          if (_keywordSearched) {
                            setState(() {});
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: _runKeywordSearch,
                      icon: const Icon(Icons.search),
                      tooltip: '開始關鍵字搜尋',
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: _selectSearchImageSource,
                      icon: const Icon(Icons.photo_camera),
                      tooltip: '用圖片搜尋類似衣服',
                    ),
                  ],
                ),
                if (hasImageQuery) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _fileImagePreview(_pickedImagePath,
                          width: 60, height: 60),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'AI 會比對衣服色彩與圖像特徵，找出相似單品。',
                          maxLines: 2,
                        ),
                      ),
                      TextButton(
                        onPressed: _clearAllSearch,
                        child: const Text('清除搜尋'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                const Divider(),
                if (!hasAnySearch)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: Text('輸入關鍵字或用圖片開始搜尋')),
                  )
                else ...[
                  if (hasImageQuery) ...[
                    const _SectionHeader(
                      title: '圖片相似搜尋',
                      subtitle: 'AI 視覺比對',
                    ),
                    if (_imageSearching)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_imageError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          _imageError!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      )
                    else if (_imageResults.isEmpty)
                      const _EmptyState(
                        icon: Icons.image_not_supported_outlined,
                        title: '找不到相似的衣服',
                        subtitle: '試試看換一張圖片或調整搜尋條件。',
                        illustration: _SearchIllustration(),
                      )
                    else
                      ..._imageResults.map(
                        (item) => ListTile(
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) =>
                                    ClothingDetailPage(item: item)));
                          },
                          leading: item.primaryImagePath != null
                              ? _fileImagePreview(item.primaryImagePath,
                                  width: 48,
                                  height: 48,
                                  fallbackIcon: item.category.icon)
                              : CircleAvatar(
                                  child: Icon(item.category.icon),
                                ),
                          title: Text(item.name),
                          subtitle: Text(item.category.label),
                        ),
                      ),
                    const Divider(),
                  ],
                  if (_keywordSearched) ...[
                    _SectionHeader(
                      title: '關鍵字結果',
                      subtitle:
                          keyword.trim().isEmpty ? '請輸入關鍵字' : '符合關鍵字',
                    ),
                    if (results.isEmpty)
                      const _EmptyState(
                        icon: Icons.search_off,
                        title: '找不到符合的衣服',
                        subtitle: '換個關鍵字或新增更多單品。',
                        illustration: _SearchIllustration(),
                      )
                    else
                      ...results.map(
                        (item) => ListTile(
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) =>
                                    ClothingDetailPage(item: item)));
                          },
                          leading: item.primaryImagePath != null
                              ? _fileImagePreview(item.primaryImagePath,
                                  width: 48,
                                  height: 48,
                                  fallbackIcon: item.category.icon)
                              : CircleAvatar(
                                  child: Icon(item.category.icon),
                                ),
                          title: Text(item.name),
                          subtitle: Text(item.category.label),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 2. 關鍵字 + 照片搜尋
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _keywordCtrl = TextEditingController();
  String? _pickedImagePath;
  List<ClothingItem> _imageResults = const [];
  bool _imageSearching = false;
  String? _imageError;
  bool _keywordSearched = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _keywordCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectSearchImageSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('用相機拍照'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('從相簿選擇'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) {
      await _pickSearchImage(source);
    }
  }

  Future<void> _pickSearchImage(ImageSource source) async {
    final result = await _picker.pickImage(source: source);
    if (result == null) return;

    setState(() {
      _pickedImagePath = result.path;
      _imageResults = const [];
      _imageError = null;
    });
    await _runImageSearch(result.path);
  }

  Future<void> _runImageSearch(String path) async {
    setState(() {
      _imageSearching = true;
      _imageError = null;
    });
    try {
      final results = await context
          .read<AppState>()
          .searchByImage(path, limit: 8, minScore: 0.72);
      if (!mounted) return;
      setState(() {
        _imageResults = results;
        _imageSearching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _imageSearching = false;
        _imageError = '圖片分析失敗，請換一張再試。';
      });
    }
  }

  void _runKeywordSearch() {
    setState(() {
      _keywordSearched = true;
    });
  }

  void _clearAllSearch() {
    _keywordCtrl.clear();
    setState(() {
      _keywordSearched = false;
      _pickedImagePath = null;
      _imageResults = const [];
      _imageError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final keyword = _keywordCtrl.text;
    final results = _keywordSearched
        ? appState.searchByKeyword(keyword)
        : const <ClothingItem>[];
    final hasImageQuery = _pickedImagePath != null;
    final hasAnySearch = _keywordSearched || hasImageQuery;

    return Scaffold(
      appBar: AppBar(
        title: const Text('搜尋衣服'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _keywordCtrl,
                    decoration: InputDecoration(
                      labelText: '關鍵字搜尋',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: '清除關鍵字',
                        onPressed: () {
                          _keywordCtrl.clear();
                          setState(() {
                            _keywordSearched = false;
                          });
                        },
                      ),
                      suffixIconConstraints: const BoxConstraints(
                        minHeight: 32,
                        minWidth: 32,
                      ),
                    ),
                    onSubmitted: (_) => _runKeywordSearch(),
                    onChanged: (_) {
                      if (_keywordSearched) {
                        setState(() {});
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _runKeywordSearch,
                  icon: const Icon(Icons.search),
                  tooltip: '開始關鍵字搜尋',
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _selectSearchImageSource,
                  icon: const Icon(Icons.photo_camera),
                  tooltip: '用圖片搜尋類似衣服',
                ),
              ],
            ),
          ),
          if (hasImageQuery)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  _fileImagePreview(_pickedImagePath, width: 60, height: 60),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'AI 會比對衣服色彩與圖像特徵，找出相似單品。',
                      maxLines: 2,
                    ),
                  ),
                  TextButton(
                    onPressed: _clearAllSearch,
                    child: const Text('清除搜尋'),
                  ),
                ],
              ),
            ),
          const Divider(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                if (!hasAnySearch)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('輸入關鍵字或用圖片開始搜尋')),
                  )
                else ...[
                  if (hasImageQuery) ...[
                    const _SectionHeader(
                      title: '圖片相似搜尋',
                      subtitle: 'AI 視覺比對',
                    ),
                    if (_imageSearching)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_imageError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          _imageError!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      )
                    else if (_imageResults.isEmpty)
                      const _EmptyState(
                        icon: Icons.image_not_supported_outlined,
                        title: '找不到相似的衣服',
                        subtitle: '試試看換一張圖片或調整搜尋條件。',
                        illustration: _SearchIllustration(),
                      )
                    else
                      ..._imageResults.map(
                        (item) => ListTile(
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) =>
                                    ClothingDetailPage(item: item)));
                          },
                          leading: item.primaryImagePath != null
                              ? _fileImagePreview(item.primaryImagePath,
                                  width: 48,
                                  height: 48,
                                  fallbackIcon: item.category.icon)
                              : CircleAvatar(
                                  child: Icon(item.category.icon),
                                ),
                          title: Text(item.name),
                          subtitle: Text(item.category.label),
                        ),
                      ),
                    const Divider(),
                  ],
                  if (_keywordSearched) ...[
                    _SectionHeader(
                      title: '關鍵字結果',
                      subtitle: keyword.trim().isEmpty ? '請輸入關鍵字' : '符合關鍵字',
                    ),
                    if (results.isEmpty)
                      const _EmptyState(
                        icon: Icons.search_off,
                        title: '找不到符合的衣服',
                        subtitle: '換個關鍵字或新增更多單品。',
                        illustration: _SearchIllustration(),
                      )
                    else
                      ...results.map(
                        (item) => ListTile(
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) =>
                                    ClothingDetailPage(item: item)));
                          },
                          leading: item.primaryImagePath != null
                              ? _fileImagePreview(item.primaryImagePath,
                                  width: 48,
                                  height: 48,
                                  fallbackIcon: item.category.icon)
                              : CircleAvatar(
                                  child: Icon(item.category.icon),
                                ),
                          title: Text(item.name),
                          subtitle: Text(item.category.label),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 3. 根據天氣推薦穿搭
class OutfitRecommendPage extends StatefulWidget {
  const OutfitRecommendPage({super.key});

  @override
  State<OutfitRecommendPage> createState() => _OutfitRecommendPageState();
}

class _OutfitRecommendPageState extends State<OutfitRecommendPage> {
  WeatherInfo? _weather;
  OutfitSuggestion? _suggestion;
  bool _loading = false;
  bool _saving = false;
  final GlobalKey _collageKey = GlobalKey();

  String _reasonFor(ClothingItem item, WeatherInfo weather) {
    final warmth = item.warmthLevel;
    if (weather.temperatureC >= 28) return '炎熱體感，選輕薄透氣更舒適。';
    if (weather.temperatureC >= 22) return '氣溫宜人，這件單穿剛剛好。';
    if (weather.temperatureC >= 16) {
      return warmth >= 3 ? '早晚微涼，保暖度剛好。' : '建議疊穿提升保暖。';
    }
    return warmth >= 4 ? '天氣偏冷，需要更高保暖度。' : '偏冷，建議外加一件外套。';
  }

  Widget _buildClothChip(String label, ClothingItem? item) {
    if (item == null || _weather == null) return const SizedBox.shrink();
    return _OutfitStoryCard(
      label: label,
      reason: _reasonFor(item, _weather!),
      item: item,
    );
  }

  Future<void> _saveToGallery(Uint8List bytes, String name) async {
    final result = await ImageGallerySaver.saveImage(bytes, name: name);
    if (!mounted) return;
    final isSuccess = result is Map &&
        (result['isSuccess'] == true || result['success'] == true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isSuccess ? '已儲存到相簿' : '儲存失敗'),
    ));
  }

  Future<Uint8List?> _loadItemBytes(
    ClothingItem item, {
    required bool removeBackground,
  }) async {
    final path = item.primaryImagePath;
    if (path == null) return null;
    if (!removeBackground) {
      return File(path).readAsBytes();
    }
    final remover = BackgroundRemovalService();
    final bytes = await remover.removeBackgroundBytes(path);
    await remover.close();
    return bytes;
  }

  Future<void> _downloadItemImage(
    ClothingItem item, {
    required bool removeBackground,
  }) async {
    if (item.primaryImagePath == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('沒有可下載的圖片')),
        );
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final bytes = await _loadItemBytes(
        item,
        removeBackground: removeBackground,
      );
      if (bytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未偵測到人像，無法去背')),
        );
        return;
      }
      await _saveToGallery(bytes, 'closet_${item.id}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildOutfitCollage(OutfitSuggestion suggestion) {
    final items = <Map<String, dynamic>>[
      if (suggestion.top != null) {'label': '上身', 'item': suggestion.top},
      if (suggestion.bottom != null) {'label': '下身', 'item': suggestion.bottom},
      if (suggestion.outerwear != null)
        {'label': '外套', 'item': suggestion.outerwear},
      ...suggestion.others.map((e) => {'label': '配件', 'item': e}),
    ];

    return Container(
      width: 720,
      color: Colors.white,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '今日穿搭',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...items.map((entry) {
            final ClothingItem item = entry['item'] as ClothingItem;
            final String label = entry['label'] as String;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F0EA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: item.primaryImagePath != null
                          ? _fileImagePreview(
                              item.primaryImagePath,
                              width: 96,
                              height: 96,
                              fallbackIcon: item.category.icon,
                              fit: BoxFit.cover,
                            )
                          : Icon(item.category.icon, size: 40),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF6C6C6C))),
                        const SizedBox(height: 4),
                        Text(
                          item.name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        if ((item.colorNote ?? '').isNotEmpty)
                          Text(
                            item.colorNote!,
                            style: const TextStyle(color: Color(0xFF6C6C6C)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  /*
  Future<void> _downloadCollage() async {
    if (_suggestion == null || _suggestion!.isEmpty) return;
    setState(() => _saving = true);
    try {
      await Future.delayed(const Duration(milliseconds: 16));
      final boundary = _collageKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await _saveToGallery(
        data.buffer.asUint8List(),
        'outfit_${DateTime.now().millisecondsSinceEpoch}',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveToGallery(Uint8List bytes, String name) async {
    final result = await ImageGallerySaver.saveImage(bytes, name: name);
    if (!mounted) return;
    final isSuccess = result is Map &&
        (result['isSuccess'] == true || result['success'] == true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isSuccess ? '已儲存到相簿' : '儲存失敗'),
    ));
  }

  Future<Uint8List?> _loadItemBytes(
    ClothingItem item, {
    required bool removeBackground,
  }) async {
    if (item.primaryImagePath == null) return null;
    if (!removeBackground) {
      return File(item.primaryImagePath!).readAsBytes();
    }
    final remover = BackgroundRemovalService();
    final bytes = await remover.removeBackgroundBytes(item.primaryImagePath!);
    await remover.close();
    return bytes;
  }

  Future<void> _downloadItemImage(
    ClothingItem item, {
    required bool removeBackground,
  }) async {
    if (item.primaryImagePath == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('沒有可下載的圖片')),
        );
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final bytes = await _loadItemBytes(
        item,
        removeBackground: removeBackground,
      );
      if (bytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未偵測到人像，無法去背')),
        );
        return;
      }
      await _saveToGallery(bytes, 'closet_${item.id}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildOutfitCollage(OutfitSuggestion suggestion) {
    final items = <Map<String, dynamic>>[
      if (suggestion.top != null) {'label': '上身', 'item': suggestion.top},
      if (suggestion.bottom != null) {'label': '下身', 'item': suggestion.bottom},
      if (suggestion.outerwear != null)
        {'label': '外套', 'item': suggestion.outerwear},
      ...suggestion.others.map((e) => {'label': '配件', 'item': e}),
    ];

    return Container(
      width: 720,
      color: Colors.white,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '今日穿搭',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...items.map((entry) {
            final ClothingItem item = entry['item'] as ClothingItem;
            final String label = entry['label'] as String;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F0EA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
      child: item.primaryImagePath != null
          ? _fileImagePreview(
              item.primaryImagePath,
              width: 96,
              height: 96,
              fallbackIcon: item.category.icon,
              fit: BoxFit.cover,
                            )
                          : Icon(item.category.icon, size: 40),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF6C6C6C))),
                        const SizedBox(height: 4),
                        Text(
                          item.name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        if ((item.colorNote ?? '').isNotEmpty)
                          Text(
                            item.colorNote!,
                            style: const TextStyle(color: Color(0xFF6C6C6C)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _downloadCollage() async {
    if (_suggestion == null || _suggestion!.isEmpty) return;
    setState(() => _saving = true);
    try {
      await Future.delayed(const Duration(milliseconds: 16));
      final boundary = _collageKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await _saveToGallery(
        data.buffer.asUint8List(),
        'outfit_${DateTime.now().millisecondsSinceEpoch}',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  */
  Future<void> _loadSuggestion(BuildContext context) async {
    setState(() => _loading = true);
    try {
      final weatherService = context.read<WeatherService>();
      final weather = await weatherService.fetchTodayWeather();
      final suggestion = context.read<AppState>().suggestOutfit(weather);
      setState(() {
        _weather = weather;
        _suggestion = suggestion;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('取得天氣失敗：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      appBar: AppBar(
        title: const Text('今日穿搭推薦'),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              child: Column(
                children: [
                  if (_weather != null)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          _weather!.condition.icon,
                          size: 32,
                        ),
                        title: Text(
                          '${_weather!.temperatureC.toStringAsFixed(1)}°C · ${_weather!.condition.label}',
                        ),
                        subtitle: Text(
                          '${_weather!.description} · 風速 ${_weather!.windKph.toStringAsFixed(1)} km/h · 降雨 ${_weather!.precipitationMm.toStringAsFixed(1)} mm',
                        ),
                      ),
                    )
                  else
                    const _EmptyState(
                      icon: Icons.wb_sunny_outlined,
                      title: '尚未取得今日天氣',
                      subtitle: '點擊下方按鈕取得天氣並推薦穿搭。',
                      illustration: _WeatherIllustration(),
                    ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_suggestion == null)
                    const SizedBox.shrink()
                  else if (_suggestion!.isEmpty)
                    const Expanded(
                      child: Center(
                        child: _EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: '衣櫃裡衣服太少',
                          subtitle: '新增幾件單品，系統就能推薦完整穿搭。',
                          illustration: _WardrobeIllustration(),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView(
                        children: [
                          _buildClothChip('上身', _suggestion!.top),
                          _buildClothChip('下身', _suggestion!.bottom),
                          _buildClothChip('外套', _suggestion!.outerwear),
                          if (_suggestion!.others.isNotEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                '其他搭配建議',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ..._suggestion!.others.map((e) => Card(
                                child: ListTile(
                                  leading: CircleAvatar(
                                    child: Icon(e.category.icon),
                                  ),
                                  title: Text(e.name),
                                  subtitle:
                                      Text(e.colorNote ?? e.category.label),
                                ),
                              )),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 72),
        child: FloatingActionButton.extended(
          onPressed: () => _loadSuggestion(context),
          icon: const Icon(Icons.refresh),
          label: const Text('取得今日推薦'),
        ),
      ),
    );
  }
}

/// 4. 試穿頁面
class TryOnPage extends StatefulWidget {
  const TryOnPage({super.key});

  @override
  State<TryOnPage> createState() => _TryOnPageState();
}

class _TryOnPageState extends State<TryOnPage> {
  final ImagePicker _picker = ImagePicker();
  String? _backgroundPath;
  String? _clothingPath;
  bool _editingOverlay = true;

  Widget _buildPreviewImage(String path) {
    if (kIsWeb) {
      return Image.network(
        path,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            const Center(child: Icon(Icons.broken_image)),
      );
    }
    return Image.file(
      File(path),
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          const Center(child: Icon(Icons.broken_image)),
    );
  }

  Future<void> _pickBackground() async {
    // TODO: 可以增加「熱門背景」列表（海邊、街景、咖啡廳等），目前先用相簿/相機示意
    final result = await _picker.pickImage(source: ImageSource.gallery);
    if (result != null) {
      setState(() => _backgroundPath = result.path);
    }
  }

  Future<void> _pickClothingImage() async {
    // 理想上：這裡應該從「衣櫃已拍好的衣服照片」中選一件
    // 目前簡化成直接從相簿選一張示意
    final result = await _picker.pickImage(source: ImageSource.gallery);
    if (result != null) {
      setState(() => _clothingPath = result.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAll = _backgroundPath != null && _clothingPath != null;
    final overlayEditing = _editingOverlay && hasAll;

    return Scaffold(
      appBar: AppBar(
        title: const Text('試穿模擬'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _pickBackground,
                  icon: const Icon(Icons.person),
                  label: const Text('選擇背景（自拍/熱門背景）'),
                ),
                OutlinedButton.icon(
                  onPressed: _pickClothingImage,
                  icon: const Icon(Icons.checkroom),
                  label: const Text('選擇衣服圖片'),
                ),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _backgroundPath = null;
                      _clothingPath = null;
                      _editingOverlay = true;
                    });
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('清除'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: hasAll
                  ? TryOnOverlay(
                      backgroundPath: _backgroundPath!,
                      clothingPath: _clothingPath!,
                      editingEnabled: overlayEditing,
                      onEditingChanged: (value) {
                        setState(() => _editingOverlay = value);
                      },
                    )
                  : _backgroundPath != null
                      ? _buildPreviewImage(_backgroundPath!)
                      : _clothingPath != null
                          ? _buildPreviewImage(_clothingPath!)
                          : Center(
                      child: Text(
                        _backgroundPath == null
                            ? '先選一張自己的全身照或想要的背景吧～'
                            : '再選一張衣服的照片，就可以拖曳/縮放來試穿！',
                        textAlign: TextAlign.center,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 4. 試穿頁面（可捲動版本）
class TryOnPageV2 extends StatefulWidget {
  const TryOnPageV2({super.key});

  @override
  State<TryOnPageV2> createState() => _TryOnPageV2State();
}

class _TryOnPageV2State extends State<TryOnPageV2> {
  final ImagePicker _picker = ImagePicker();
  String? _backgroundPath;
  String? _clothingPath;
  bool _editingOverlay = true;

  Widget _buildPreviewImage(String path) {
    if (kIsWeb) {
      return Image.network(
        path,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            const Center(child: Icon(Icons.broken_image)),
      );
    }
    return Image.file(
      File(path),
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          const Center(child: Icon(Icons.broken_image)),
    );
  }

  Future<void> _pickBackground() async {
    final result = await _picker.pickImage(source: ImageSource.gallery);
    if (result != null) {
      setState(() => _backgroundPath = result.path);
    }
  }

  Future<void> _pickClothingImage() async {
    final result = await _picker.pickImage(source: ImageSource.gallery);
    if (result != null) {
      setState(() => _clothingPath = result.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAll = _backgroundPath != null && _clothingPath != null;
    final overlayEditing = _editingOverlay && hasAll;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('試穿模擬'),
      ),
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                physics: overlayEditing
                    ? const NeverScrollableScrollPhysics()
                    : const ClampingScrollPhysics(),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            '智慧試穿流程',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text('選一張背景，再挑衣服，就能拖曳縮放試穿。'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _pickBackground,
                        icon: const Icon(Icons.person),
                        label: const Text('選擇背景（自拍/熱門背景）'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _pickClothingImage,
                        icon: const Icon(Icons.checkroom),
                        label: const Text('選擇衣服圖片'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _backgroundPath = null;
                            _clothingPath = null;
                            _editingOverlay = true;
                          });
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('清除'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (hasAll)
                    SizedBox(
                      height: 520,
                      child: TryOnOverlay(
                        backgroundPath: _backgroundPath!,
                        clothingPath: _clothingPath!,
                        editingEnabled: overlayEditing,
                        onEditingChanged: (value) {
                          setState(() => _editingOverlay = value);
                        },
                      ),
                    )
                  else
                    SizedBox(
                      height: 360,
                      child: _backgroundPath != null
                          ? _buildPreviewImage(_backgroundPath!)
                          : _clothingPath != null
                              ? _buildPreviewImage(_clothingPath!)
                              : Center(
                        child: Text(
                          _backgroundPath == null
                              ? '先選一張自己的全身照或想要的背景吧～'
                              : '再選一張衣服的照片，就可以拖曳/縮放來試穿！',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OutfitHubPage extends StatelessWidget {
  const OutfitHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('穿搭'),
          bottom: const TabBar(
            tabs: [
              Tab(text: '穿搭推薦'),
              Tab(text: '日曆'),
            ],
          ),
        ),
        body: Stack(
          children: [
            const AppBackground(),
            const SafeArea(
              child: TabBarView(
                children: [
                  OutfitRecommendTab(),
                  OutfitCalendarTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3. 穿搭推薦（天氣/場合/行程）
class OutfitRecommendTab extends StatefulWidget {
  const OutfitRecommendTab({super.key});

  @override
  State<OutfitRecommendTab> createState() => _OutfitRecommendTabState();
}

class _OutfitRecommendTabState extends State<OutfitRecommendTab> {
  static const _calendarStorageKey = 'outfit_calendar_entries_v1';
  WeatherInfo? _weather;
  OutfitSuggestion? _weatherSuggestion;
  bool _loading = false;
  bool _saving = false;
  final GlobalKey _collageKey = GlobalKey();
  String _selectedOccasion = '休閒';
  OutfitSuggestion? _occasionSuggestion;
  final TextEditingController _planController = TextEditingController();
  OutfitSuggestion? _planSuggestion;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final appState = context.read<AppState>();
    _occasionSuggestion = _suggestByOccasion(appState, _selectedOccasion);
  }

  @override
  void dispose() {
    _planController.dispose();
    super.dispose();
  }

  Future<void> _saveToGallery(Uint8List bytes, String name) async {
    final result = await ImageGallerySaver.saveImage(bytes, name: name);
    if (!mounted) return;
    final isSuccess = result is Map &&
        (result['isSuccess'] == true || result['success'] == true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isSuccess ? '已儲存到相簿' : '儲存失敗'),
    ));
  }

  Future<Uint8List?> _loadItemBytes(
    ClothingItem item, {
    required bool removeBackground,
  }) async {
    if (item.primaryImagePath == null) return null;
    if (!removeBackground) {
      return File(item.primaryImagePath!).readAsBytes();
    }
    final remover = BackgroundRemovalService();
    final bytes = await remover.removeBackgroundBytes(item.primaryImagePath!);
    await remover.close();
    return bytes;
  }

  Future<void> _downloadItemImage(
    ClothingItem item, {
    required bool removeBackground,
  }) async {
    if (item.primaryImagePath == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('沒有可下載的圖片')),
        );
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final bytes = await _loadItemBytes(
        item,
        removeBackground: removeBackground,
      );
      if (bytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未偵測到人像，無法去背')),
        );
        return;
      }
      await _saveToGallery(bytes, 'closet_${item.id}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildOutfitCollage(OutfitSuggestion suggestion) {
    final items = <Map<String, dynamic>>[
      if (suggestion.top != null) {'label': '上身', 'item': suggestion.top},
      if (suggestion.bottom != null) {'label': '下身', 'item': suggestion.bottom},
      if (suggestion.outerwear != null)
        {'label': '外套', 'item': suggestion.outerwear},
      ...suggestion.others.map((e) => {'label': '配件', 'item': e}),
    ];

    return Container(
      width: 720,
      color: Colors.white,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '今日穿搭',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...items.map((entry) {
            final ClothingItem item = entry['item'] as ClothingItem;
            final String label = entry['label'] as String;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F0EA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                      child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: item.primaryImagePath != null
                          ? _fileImagePreview(
                              item.primaryImagePath,
                              width: 96,
                              height: 96,
                              fallbackIcon: item.category.icon,
                              fit: BoxFit.cover,
                            )
                          : Icon(item.category.icon, size: 40),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF6C6C6C))),
                        const SizedBox(height: 4),
                        Text(
                          item.name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        if ((item.colorNote ?? '').isNotEmpty)
                          Text(
                            item.colorNote!,
                            style: const TextStyle(color: Color(0xFF6C6C6C)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _downloadCollage() async {
    if (_weatherSuggestion == null || _weatherSuggestion!.isEmpty) return;
    setState(() => _saving = true);
    try {
      await Future.delayed(const Duration(milliseconds: 16));
      final boundary = _collageKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await _saveToGallery(
        data.buffer.asUint8List(),
        'outfit_${DateTime.now().millisecondsSinceEpoch}',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _reasonFor(ClothingItem item, WeatherInfo weather) {
    final warmth = item.warmthLevel;
    if (weather.temperatureC >= 28) return '炎熱體感，選輕薄透氣更舒適。';
    if (weather.temperatureC >= 22) return '氣溫宜人，這件單穿剛剛好。';
    if (weather.temperatureC >= 16) {
      return warmth >= 3 ? '早晚微涼，保暖度剛好。' : '建議疊穿提升保暖。';
    }
    return warmth >= 4 ? '天氣偏冷，需要更高保暖度。' : '偏冷，建議外加一件外套。';
  }

  Future<void> _loadSuggestion(BuildContext context) async {
    setState(() => _loading = true);
    try {
      final weatherService = context.read<WeatherService>();
      final weather = await weatherService.fetchTodayWeather();
      final suggestion = context.read<AppState>().suggestOutfit(weather);
      setState(() {
        _weather = weather;
        _weatherSuggestion = suggestion;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('取得天氣失敗：$e')),
        );
      }
    }
  }

  Widget _buildClothChip(String label, ClothingItem? item) {
    if (item == null) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: item.primaryImagePath != null
            ? _fileImagePreview(item.primaryImagePath,
                width: 48, height: 48, fallbackIcon: item.category.icon)
            : CircleAvatar(
                child: Icon(item.category.icon),
              ),
        title: Text(item.name),
        subtitle: Text('$label · ${item.colorNote ?? ''}'),
      ),
    );
  }

  Widget _buildDownloadRow(ClothingItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: _saving
                ? null
                : () => _downloadItemImage(item, removeBackground: false),
            icon: const Icon(Icons.download),
            label: const Text('下載原圖'),
          ),
          OutlinedButton.icon(
            onPressed: _saving
                ? null
                : () => _downloadItemImage(item, removeBackground: true),
            icon: const Icon(Icons.auto_fix_high),
            label: const Text('去背下載'),
          ),
        ],
      ),
    );
  }

  OutfitSuggestion _suggestFromItems(List<ClothingItem> items) {
    if (items.isEmpty) return OutfitSuggestion();
    ClothingItem? pick(ClothingCategory category) {
      final candidates = items.where((e) => e.category == category).toList();
      if (candidates.isEmpty) return null;
      candidates.sort((a, b) {
        final diffA = (a.warmthLevel - 3).abs();
        final diffB = (b.warmthLevel - 3).abs();
        return diffA.compareTo(diffB);
      });
      return candidates.first;
    }

    final top = pick(ClothingCategory.top);
    final bottom = pick(ClothingCategory.bottom);
    final outer = pick(ClothingCategory.outerwear);
    final others = items
        .where((e) =>
            e.category != ClothingCategory.top &&
            e.category != ClothingCategory.bottom &&
            e.category != ClothingCategory.outerwear)
        .take(3)
        .toList();
    return OutfitSuggestion(
      top: top,
      bottom: bottom,
      outerwear: outer,
      others: others,
    );
  }

  OutfitSuggestion _suggestByOccasion(AppState appState, String occasion) {
    final keyword = occasion.toLowerCase();
    final matches = appState.items.where((item) {
      final name = item.name.toLowerCase();
      final tags = item.tags.map((t) => t.toLowerCase());
      return name.contains(keyword) ||
          tags.any((tag) => tag.contains(keyword));
    }).toList();
    final candidates = matches.isNotEmpty ? matches : appState.items.toList();
    return _suggestFromItems(candidates);
  }

  OutfitSuggestion _suggestByPlan(AppState appState, String keyword) {
    final lower = keyword.toLowerCase();
    final matches = appState.items.where((item) {
      final name = item.name.toLowerCase();
      final color = (item.colorNote ?? '').toLowerCase();
      final tags = item.tags.map((t) => t.toLowerCase());
      return name.contains(lower) ||
          color.contains(lower) ||
          tags.any((tag) => tag.contains(lower));
    }).toList();
    return _suggestFromItems(matches);
  }

  Future<String?> _loadTodayPlanKeyword() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_calendarStorageKey);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final now = DateUtils.dateOnly(DateTime.now());
      final m = now.month.toString().padLeft(2, '0');
      final d = now.day.toString().padLeft(2, '0');
      final key = '${now.year}-$m-$d';
      final entry = decoded[key];
      if (entry is! Map<String, dynamic>) return null;
      final title = (entry['title'] ?? '').toString().trim();
      return title.isEmpty ? null : title;
    } catch (_) {
      return null;
    }
  }

  Widget _buildSuggestionCards(
    OutfitSuggestion suggestion, {
    required String reason,
  }) {
    if (suggestion.isEmpty) {
      return const _EmptyState(
        icon: Icons.inventory_2_outlined,
        title: '找不到合適的衣物',
        subtitle: '可以先新增幾件衣物或調整條件。',
        illustration: _WardrobeIllustration(),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (suggestion.top != null)
          _OutfitStoryCard(
            label: '上身',
            reason: reason,
            item: suggestion.top,
          ),
        if (suggestion.bottom != null)
          _OutfitStoryCard(
            label: '下身',
            reason: reason,
            item: suggestion.bottom,
          ),
        if (suggestion.outerwear != null)
          _OutfitStoryCard(
            label: '外套',
            reason: reason,
            item: suggestion.outerwear,
          ),
        if (suggestion.others.isNotEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '其他搭配建議',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ...suggestion.others.map(
          (e) => Card(
            child: ListTile(
              leading: CircleAvatar(child: Icon(e.category.icon)),
              title: Text(e.name),
              subtitle: Text(e.colorNote ?? e.category.label),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const _SectionHeader(
          title: '天氣推薦',
          subtitle: '依天氣自動搭配',
        ),
        if (_weather != null)
          Card(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xFFF6EFE8), Color(0xFFF1E7DD)],
                ),
              ),
              child: ListTile(
                leading: Icon(
                  _weather!.condition.icon,
                  size: 32,
                ),
                title: Text(
                  '${_weather!.temperatureC.toStringAsFixed(1)}°C · ${_weather!.condition.label}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${_weather!.description} · 風速 ${_weather!.windKph.toStringAsFixed(1)} km/h · 降雨 ${_weather!.precipitationMm.toStringAsFixed(1)} mm',
                ),
              ),
            ),
          )
        else
          const _EmptyState(
            icon: Icons.wb_sunny_outlined,
            title: '尚未取得今日天氣',
            subtitle: '點擊下方按鈕取得天氣並推薦穿搭。',
            illustration: _WeatherIllustration(),
          ),
        const SizedBox(height: 12),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_weatherSuggestion == null)
          const SizedBox.shrink()
        else if (_weatherSuggestion!.isEmpty)
          const _EmptyState(
            icon: Icons.inventory_2_outlined,
            title: '衣櫃裡衣服太少',
            subtitle: '新增幾件單品，系統就能推薦完整穿搭。',
            illustration: _WardrobeIllustration(),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SectionHeader(
                title: '天氣推薦結果',
                subtitle: '今日穿搭',
              ),
              if (_weatherSuggestion!.top != null)
                _OutfitStoryCard(
                  label: '上身',
                  reason: _reasonFor(_weatherSuggestion!.top!, _weather!),
                  item: _weatherSuggestion!.top,
                ),
              if (_weatherSuggestion!.top != null)
                _buildDownloadRow(_weatherSuggestion!.top!),
              if (_weatherSuggestion!.bottom != null)
                _OutfitStoryCard(
                  label: '下身',
                  reason: _reasonFor(_weatherSuggestion!.bottom!, _weather!),
                  item: _weatherSuggestion!.bottom,
                ),
              if (_weatherSuggestion!.bottom != null)
                _buildDownloadRow(_weatherSuggestion!.bottom!),
              if (_weatherSuggestion!.outerwear != null)
                _OutfitStoryCard(
                  label: '外套',
                  reason: _reasonFor(_weatherSuggestion!.outerwear!, _weather!),
                  item: _weatherSuggestion!.outerwear,
                ),
              if (_weatherSuggestion!.outerwear != null)
                _buildDownloadRow(_weatherSuggestion!.outerwear!),
              if (_weatherSuggestion!.others.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '其他搭配建議',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ..._weatherSuggestion!.others.map(
                (e) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(e.category.icon),
                        ),
                        title: Text(e.name),
                        subtitle: Text(e.colorNote ?? e.category.label),
                      ),
                    ),
                    _buildDownloadRow(e),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _saving ? null : _downloadCollage,
                icon: const Icon(Icons.download),
                label: const Text('下載今日穿搭'),
              ),
              Offstage(
                offstage: true,
                child: RepaintBoundary(
                  key: _collageKey,
                  child: _buildOutfitCollage(_weatherSuggestion!),
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => _loadSuggestion(context),
          icon: const Icon(Icons.refresh),
          label: const Text('取得今日推薦'),
        ),
        const SizedBox(height: 20),
        const _SectionHeader(
          title: '場合推薦',
          subtitle: '依場合快速搭配',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in const [
                      '休閒',
                      '通勤',
                      '正式',
                      '運動',
                      '約會',
                      '戶外',
                    ])
                      ChoiceChip(
                        label: Text(option),
                        selected: _selectedOccasion == option,
                        onSelected: (value) {
                          if (!value) return;
                          setState(() {
                            _selectedOccasion = option;
                            _occasionSuggestion =
                                _suggestByOccasion(appState, option);
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_occasionSuggestion != null)
                  _buildSuggestionCards(
                    _occasionSuggestion!,
                    reason: '符合$_selectedOccasion場合',
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionHeader(
          title: '行程推薦',
          subtitle: '輸入關鍵字找對應穿搭',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _planController,
                  decoration: const InputDecoration(
                    labelText: '行程名稱或關鍵字',
                    hintText: '例如：旅遊 / 健身 / 開會',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    var keyword = _planController.text.trim();
                    if (keyword.isEmpty) {
                      final fromCalendar = await _loadTodayPlanKeyword();
                      if (fromCalendar != null) {
                        keyword = fromCalendar;
                        _planController.text = fromCalendar;
                      } else {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('請先輸入行程名稱')),
                        );
                        return;
                      }
                    }
                    setState(() {
                      _planSuggestion = _suggestByPlan(appState, keyword);
                    });
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('產生行程推薦'),
                ),
                const SizedBox(height: 12),
                if (_planSuggestion != null)
                  _buildSuggestionCards(
                    _planSuggestion!,
                    reason: '符合行程需求',
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ScheduleEntry {
  String title;
  final List<String> itemIds;

  _ScheduleEntry({
    this.title = '',
    List<String>? itemIds,
  }) : itemIds = itemIds ?? [];
}

class OutfitCalendarTab extends StatefulWidget {
  const OutfitCalendarTab({super.key});

  @override
  State<OutfitCalendarTab> createState() => _OutfitCalendarTabState();
}

class _OutfitCalendarTabState extends State<OutfitCalendarTab> {
  static const _storageKey = 'outfit_calendar_entries_v1';
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  final Map<DateTime, _ScheduleEntry> _entries = {};
  final TextEditingController _titleController = TextEditingController();
  String? _pendingItemId;

  @override
  void initState() {
    super.initState();
    _syncController();
    _loadEntries();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  DateTime _normalize(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  void _syncController() {
    final entry = _entries[_selectedDate];
    _titleController.text = entry?.title ?? '';
  }

  void _selectDate(DateTime date) {
    setState(() {
      _selectedDate = _normalize(date);
      _pendingItemId = null;
      _syncController();
    });
  }

  void _updateTitle(String value) {
    final entry = _entries[_selectedDate] ?? _ScheduleEntry();
    entry.title = value;
    if (entry.title.trim().isEmpty && entry.itemIds.isEmpty) {
      _entries.remove(_selectedDate);
    } else {
      _entries[_selectedDate] = entry;
    }
    setState(() {});
    _saveEntries();
  }

  void _addItem(String itemId) {
    final entry = _entries[_selectedDate] ?? _ScheduleEntry();
    if (!entry.itemIds.contains(itemId)) {
      entry.itemIds.add(itemId);
    }
    _entries[_selectedDate] = entry;
    setState(() {});
    _saveEntries();
  }

  void _removeItem(String itemId) {
    final entry = _entries[_selectedDate];
    if (entry == null) return;
    entry.itemIds.remove(itemId);
    if (entry.itemIds.isEmpty && entry.title.trim().isEmpty) {
      _entries.remove(_selectedDate);
    }
    setState(() {});
    _saveEntries();
  }

  void _changeMonth(int offset) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + offset);
    });
  }

  String _dateKey(DateTime date) {
    final d = _normalize(date);
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  DateTime? _parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day);
  }

  Future<void> _loadEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      _entries.clear();
      decoded.forEach((key, value) {
        if (value is! Map<String, dynamic>) return;
        final date = _parseDateKey(key);
        if (date == null) return;
        final title = (value['title'] ?? '').toString();
        final itemsRaw = value['itemIds'];
        final itemIds = <String>[];
        if (itemsRaw is List) {
          for (final item in itemsRaw) {
            if (item is String) itemIds.add(item);
          }
        }
        _entries[date] = _ScheduleEntry(title: title, itemIds: itemIds);
      });
      if (mounted) {
        _syncController();
        setState(() {});
      }
    } catch (_) {}
  }

  Future<void> _saveEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{};
    _entries.forEach((date, entry) {
      data[_dateKey(date)] = {
        'title': entry.title,
        'itemIds': entry.itemIds,
      };
    });
    await prefs.setString(_storageKey, jsonEncode(data));
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<AppState>().items;
    final itemById = {for (final item in items) item.id: item};
    final entry = _entries[_selectedDate];
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final leadingEmpty = firstDay.weekday - 1;
    final totalCells = leadingEmpty + daysInMonth;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => _changeMonth(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_focusedMonth.year}年${_focusedMonth.month}月',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              onPressed: () => _changeMonth(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text('一'),
            Text('二'),
            Text('三'),
            Text('四'),
            Text('五'),
            Text('六'),
            Text('日'),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
          ),
          itemCount: totalCells,
          itemBuilder: (context, index) {
            if (index < leadingEmpty) {
              return const SizedBox.shrink();
            }
            final day = index - leadingEmpty + 1;
            final date = DateTime(_focusedMonth.year, _focusedMonth.month, day);
            final normalized = _normalize(date);
            final isSelected = normalized == _selectedDate;
            final hasEntry = _entries.containsKey(normalized);
            return InkWell(
              onTap: () => _selectDate(date),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF6D1F2A)
                      : hasEntry
                          ? const Color(0x1A6D1F2A)
                          : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE7DED3)),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$day',
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF2E2A27),
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const _SectionHeader(
          title: '行程內容',
          subtitle: '點選日期後輸入行程與衣物',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_selectedDate.year}/${_selectedDate.month}/${_selectedDate.day}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: '行程名稱',
                    hintText: '例如：朋友聚會',
                  ),
                  onChanged: (value) => _updateTitle(value),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const _EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: '還沒有衣物資料',
                    subtitle: '先到衣櫃新增衣物，才能安排到行程。',
                    illustration: _WardrobeIllustration(),
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    value: _pendingItemId,
                    items: [
                      for (final item in items)
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(item.name),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      _pendingItemId = value;
                    }),
                    decoration: const InputDecoration(labelText: '選擇衣物'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _pendingItemId == null
                        ? null
                        : () => _addItem(_pendingItemId!),
                    icon: const Icon(Icons.add),
                    label: const Text('加入行程'),
                  ),
                ],
                const SizedBox(height: 12),
                if (entry == null ||
                    (entry.title.trim().isEmpty && entry.itemIds.isEmpty))
                  const Text('尚未安排內容。')
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (entry.title.trim().isNotEmpty)
                        Chip(
                          label: Text(entry.title),
                          backgroundColor: const Color(0x1A6D1F2A),
                        ),
                      for (final itemId in entry.itemIds)
                        InputChip(
                          label: Text(
                            itemById[itemId]?.name ?? '已刪除衣物',
                          ),
                          onDeleted: () => _removeItem(itemId),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
