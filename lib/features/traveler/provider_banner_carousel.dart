import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/widgets/safar_photo.dart';

typedef ProviderBanner = ({
  String image,
  String title,
  String subtitle,
  VoidCallback onTap,
});

class ProviderBannerCarousel extends StatefulWidget {
  const ProviderBannerCarousel({super.key, required this.items});
  final List<ProviderBanner> items;
  @override
  State<ProviderBannerCarousel> createState() => _ProviderBannerCarouselState();
}

class _ProviderBannerCarouselState extends State<ProviderBannerCarousel> {
  final _pages = PageController();
  Timer? _timer;
  int _current = 0;
  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (mounted && widget.items.length > 1 && _pages.hasClients)
        _pages.animateToPage(
          (_current + 1) % widget.items.length,
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeInOutCubic,
        );
    });
  }

  @override
  void didUpdateWidget(covariant ProviderBannerCarousel old) {
    super.didUpdateWidget(old);
    if (_current >= widget.items.length) {
      _current = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(0);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty)
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.travel_explore, size: 34),
            SizedBox(height: 16),
            Text(
              'Your next trip starts here.',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 8),
            Text(
              'Explore the latest stays, cars and trips from Safar providers.',
            ),
          ],
        ),
      );
    return SizedBox(
      height: 206,
      child: Listener(
        onPointerDown: (_) => _timer?.cancel(),
        onPointerUp: (_) => _start(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              PageView.builder(
                controller: _pages,
                itemCount: widget.items.length,
                onPageChanged: (i) => setState(() => _current = i),
                itemBuilder: (context, i) {
                  final item = widget.items[i];
                  return Material(
                    child: InkWell(
                      onTap: item.onTap,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          SafarPhoto(item.image, fit: BoxFit.cover),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x22000000), Color(0xE6002428)],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 35),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                const Text(
                                  'DISCOVER ON SAFAR',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  item.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Positioned(
                            top: 14,
                            right: 14,
                            child: CircleAvatar(
                              radius: 17,
                              backgroundColor: Color(0x33FFFFFF),
                              child: Icon(
                                Icons.north_east,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              Positioned(
                left: 20,
                bottom: 16,
                child: Row(
                  children: [
                    for (var i = 0; i < widget.items.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: _current == i ? 22 : 5,
                        height: 5,
                        margin: const EdgeInsets.only(right: 5),
                        decoration: BoxDecoration(
                          color: _current == i ? Colors.white : Colors.white38,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
