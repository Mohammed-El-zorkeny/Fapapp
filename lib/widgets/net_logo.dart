import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../utils/auth_theme.dart';

/// Square white tile showing a logo from a URL, or [fallback] when there is no logo
/// or it fails to load.
class NetLogo extends StatelessWidget {
  final String? url;
  final double size;
  final Widget fallback;
  final double radius;

  const NetLogo({
    super.key,
    required this.url,
    required this.fallback,
    this.size = 48,
    this.radius = 16,
  });

  bool get _hasUrl => (url ?? '').trim().startsWith('http');

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: BrandColors.softShadow,
      ),
      child: _hasUrl
          ? Padding(
              padding: EdgeInsets.all(size * 0.12),
              child: Image.network(
                url!.trim(),
                fit: BoxFit.contain,
                webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                // the fallback stays until the logo is really drawn, so a slow or dead link never
                // leaves an empty tile (on the web the image element reports no frames: left as is)
                frameBuilder: kIsWeb
                    ? null
                    : (_, child, frame, wasSynchronouslyLoaded) =>
                        (wasSynchronouslyLoaded || frame != null) ? child : fallback,
                errorBuilder: (_, __, ___) => fallback,
              ),
            )
          : fallback,
    );
  }
}
