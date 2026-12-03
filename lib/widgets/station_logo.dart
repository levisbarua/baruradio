import 'package:flutter/material.dart';
import '../models/station.dart';
import '../services/station_service.dart';

class StationLogo extends StatelessWidget {
  final RadioStation station;
  final double size;
  final double borderRadius;

  const StationLogo({
    super.key,
    required this.station,
    this.size = 44,
    this.borderRadius = 10,
  });

  String _resolveAssetLogo() {
    if (station.assetLogo.isNotEmpty) return station.assetLogo;
    final normUrl = station.streamUrl.trim().toLowerCase();
    final normName = station.name.trim().toLowerCase();
    for (final c in StationService.curatedStations) {
      if (normUrl.isNotEmpty && c.streamUrl.toLowerCase() == normUrl) {
        return c.assetLogo;
      }
      if (normName.isNotEmpty && c.name.toLowerCase() == normName) {
        return c.assetLogo;
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: Colors.white.withAlpha(24), width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((borderRadius - 1).clamp(0, borderRadius)),
        child: _buildImage(),
      ),
    );
  }

  Widget _buildImage() {
    final assetPath = _resolveAssetLogo();
    if (assetPath.isNotEmpty) {
      return Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildNetworkOrBadge(),
      );
    }
    return _buildNetworkOrBadge();
  }

  Widget _buildNetworkOrBadge() {
    final fav = station.favicon.trim();
    final isValidRasterUrl = fav.isNotEmpty &&
        fav.toLowerCase() != 'null' &&
        (fav.startsWith('http://') || fav.startsWith('https://')) &&
        !fav.toLowerCase().endsWith('.svg');

    if (isValidRasterUrl) {
      return Image.network(
        fav,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildBroadcastBadge();
        },
        errorBuilder: (context, error, stackTrace) => _buildBroadcastBadge(),
      );
    }
    return _buildBroadcastBadge();
  }

  Widget _buildBroadcastBadge() {
    final cleanName = station.name.trim();
    final freqMatch = RegExp(r'\b(\d{2,3}(?:\.\d)?)\b').firstMatch(cleanName);
    final hasFreq = freqMatch != null;

    final words = cleanName
        .split(RegExp(r'[\s\-_:|/]+'))
        .where((w) => w.isNotEmpty)
        .toList();

    String centerText = 'FM';
    if (hasFreq) {
      centerText = freqMatch.group(1)!;
    } else if (words.length >= 2) {
      final first = words[0].replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      final second = words[1].replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      if (first.length <= 4 && first.length >= 2) {
        centerText = first.toUpperCase();
      } else if (first.isNotEmpty && second.isNotEmpty) {
        centerText = '${first[0]}${second[0]}'.toUpperCase();
      }
    } else if (words.isNotEmpty) {
      final alpha = words[0].replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      if (alpha.isNotEmpty) {
        centerText = alpha.substring(0, alpha.length >= 3 ? 3 : alpha.length).toUpperCase();
      }
    }

    final bannerText = cleanName.toUpperCase();

    final hash = cleanName.codeUnits.fold<int>(0, (acc, c) => acc + c);
    const palettes = [
      [Color(0xFF2563EB), Color(0xFF0A0E1A)],
      [Color(0xFF1D4ED8), Color(0xFF000000)],
      [Color(0xFF3B82F6), Color(0xFF0F172A)],
      [Color(0xFF0284C7), Color(0xFF050811)],
      [Color(0xFF1E40AF), Color(0xFF020617)],
      [Color(0xFF0369A1), Color(0xFF000000)],
    ];
    final colors = palettes[hash % palettes.length];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
      ),
      child: CustomPaint(
        painter: _BroadcastRingsPainter(),
        child: Padding(
          padding: EdgeInsets.all(size * 0.08),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top FM / LIVE Pill
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: size * 0.12,
                  vertical: size * 0.02,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withAlpha(90),
                  borderRadius: BorderRadius.circular(size * 0.14),
                  border: Border.all(
                    color: Colors.white.withAlpha(80),
                    width: 0.6,
                  ),
                ),
                child: Text(
                  hasFreq ? 'FM' : 'LIVE',
                  style: TextStyle(
                    color: Colors.white.withAlpha(235),
                    fontSize: (size * 0.13).clamp(6.0, 13.0),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    height: 1.1,
                  ),
                ),
              ),
              // Center Frequency or Callsign
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    centerText,
                    maxLines: 1,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: size * 0.30,
                      letterSpacing: 0.3,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              // Bottom Dark Banner Pill
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: size * 0.06,
                  vertical: size * 0.035,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A0E1A).withAlpha(185),
                  borderRadius: BorderRadius.circular(size * 0.10),
                ),
                child: Text(
                  bannerText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withAlpha(245),
                    fontSize: (size * 0.135).clamp(6.0, 12.0),
                    fontWeight: FontWeight.w700,
                    height: 1.05,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BroadcastRingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.45);
    final paint = Paint()
      ..color = Colors.white.withAlpha(32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.025).clamp(0.8, 2.0);

    for (final factor in [0.30, 0.42, 0.54]) {
      canvas.drawCircle(center, size.width * factor, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
