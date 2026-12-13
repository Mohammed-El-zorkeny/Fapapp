import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';

class AdDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> ad;

  const AdDetailsScreen({super.key, required this.ad});

  @override
  State<AdDetailsScreen> createState() => _AdDetailsScreenState();
}

class _AdDetailsScreenState extends State<AdDetailsScreen> {
  late final PageController _pageController;
  Timer? _autoScrollTimer;
  int _currentPage = 0;
  late final List<String> _imageUrls;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    // Parse comma-separated image URLs
    final rawUrl = (widget.ad['imageUrl'] ?? widget.ad['image'] ?? '').toString();
    _imageUrls = rawUrl.split(',').map((u) => u.trim()).where((u) => u.isNotEmpty && u.startsWith('http')).toList();
    
    // Auto-scroll every 3 seconds if multiple images
    if (_imageUrls.length > 1) {
      _autoScrollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (mounted) {
          _currentPage = (_currentPage + 1) % _imageUrls.length;
          _pageController.animateToPage(_currentPage, duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
        }
      });
    }
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    final String title = (ad['titleAr'] ?? ad['title'] ?? 'إعلان').toString();
    final String body = (ad['descriptionAr'] ?? ad['body'] ?? ad['description'] ?? '').toString();
    final String date = (ad['startDate'] ?? ad['createdAt'] ?? ad['date'] ?? '').toString();
    final String adType = (ad['adType'] ?? ad['tag'] ?? ad['category'] ?? '').toString();
    final bool hasImages = _imageUrls.isNotEmpty;
    final double topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: BrandColors.background,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Images (or crimson header) with back tile and page dots
              SizedBox(
                height: hasImages ? 320 + topPadding : 220 + topPadding,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    hasImages
                        ? Container(
                            color: BrandColors.crimsonInk,
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: _imageUrls.length,
                              onPageChanged: (index) => setState(() => _currentPage = index),
                              itemBuilder: (context, index) => Image.network(webHtmlElementStrategy: WebHtmlElementStrategy.prefer, 
                                _imageUrls[index],
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => _gradientHeader(),
                              ),
                            ),
                          )
                        : _gradientHeader(),
                    Positioned(
                      top: topPadding + 12,
                      right: 16,
                      child: BrandTile(
                        onTap: () => Navigator.pop(context),
                        child: const Icon(Icons.arrow_forward_ios_rounded, size: 18, color: BrandColors.ink),
                      ),
                    ),
                    if (_imageUrls.length > 1)
                      Positioned(
                        bottom: 40,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_imageUrls.length, (index) {
                            final bool on = _currentPage == index;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: on ? 20 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: on ? Colors.white : Colors.white.withOpacity(0.5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            );
                          }),
                        ),
                      ),
                  ],
                ),
              ),

              // Content sheet
              Transform.translate(
                offset: const Offset(0, -24),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  decoration: const BoxDecoration(
                    color: BrandColors.background,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (adType.isNotEmpty) ...[BrandChip(_adTypeLabel(adType), tone: _tagTone(adType)), const SizedBox(width: 8)],
                          if (date.isNotEmpty) Text(_formatDate(date), style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(title,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: BrandColors.ink, height: 1.4)),
                      if (body.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          body.replaceAll(RegExp(r'\r\n|\r|\n'), '\n').replaceAll(RegExp(r'[#*\[\]\(\)]'), ''),
                          style: TextStyle(fontSize: 14.5, color: BrandColors.ink80, height: 1.9),
                        ),
                      ],
                      if (_imageUrls.length > 1) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 60,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _imageUrls.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (context, i) => GestureDetector(
                              onTap: () => _pageController.animateToPage(i,
                                  duration: const Duration(milliseconds: 350), curve: Curves.easeInOut),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 60,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: i == _currentPage ? BrandColors.crimson : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(webHtmlElementStrategy: WebHtmlElementStrategy.prefer, _imageUrls[i], fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(color: BrandColors.crimson08)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.04, end: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gradientHeader() {
    return Container(
      decoration: const BoxDecoration(gradient: BrandColors.header),
      child: Center(child: Icon(Icons.campaign_outlined, color: Colors.white.withOpacity(0.4), size: 72)),
    );
  }

  BrandTone _tagTone(String adType) {
    if (adType == 'OFFER' || adType == 'DISCOUNT') return BrandTone.ok;
    if (adType == 'ALERT' || adType == 'WARNING') return BrandTone.warn;
    if (adType == 'NEW') return BrandTone.gold;
    return BrandTone.crimson;
  }
  String _adTypeLabel(String adType) {
    switch (adType) {
      case 'CARD': return 'منتج';
      case 'FULL': return 'إعلان';
      case 'OFFER': return 'عرض';
      case 'DISCOUNT': return 'خصم';
      case 'ALERT': return 'تنبيه';
      case 'NEW': return 'جديد';
      default: return adType;
    }
  }

  String _formatDate(String raw) {
    try {
      // Handle dd-MM-yyyy format
      if (raw.contains('-') && raw.length == 10) {
        final parts = raw.split('-');
        if (parts.length == 3 && parts[0].length == 2) {
          return '${parts[0]}/${parts[1]}/${parts[2]}';
        }
      }
      final dt = DateTime.parse(raw);
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return raw;
    }
  }
}
