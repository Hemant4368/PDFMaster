import 'package:flutter/material.dart';

import '../../app/constants/tool_catalog.dart';
import '../../app/theme/app_theme.dart';

/// Original PDFly brand mark (not derived from the reference app's assets).
class PdflyLogo extends StatelessWidget {
  const PdflyLogo({super.key, this.fontSize = 23, this.showMark = true});

  final double fontSize;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mark = Container(
      width: fontSize * 1.38,
      height: fontSize * 1.38,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF7A6E), Color(0xFFFF4F45)],
        ),
        borderRadius: BorderRadius.circular(fontSize * 0.42),
        boxShadow: [
          BoxShadow(
            color: c.primary.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        Icons.auto_stories_rounded,
        color: Colors.white,
        size: fontSize * 0.86,
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[mark, SizedBox(width: fontSize * 0.28)],
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: c.textPrimary,
            ),
            children: [
              const TextSpan(text: 'PDF'),
              TextSpan(
                text: 'ly',
                style: TextStyle(color: c.primary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Original stacked-page glyph for tool tiles.
class ToolGlyph extends StatelessWidget {
  const ToolGlyph({super.key, required this.tool, this.size = 54});

  final ToolDefinition tool;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 0,
            top: 0,
            child: Transform.rotate(
              angle: 0.12,
              child: Container(
                width: size * 0.72,
                height: size * 0.8,
                decoration: BoxDecoration(
                  color: tool.tint.withValues(alpha: dark ? 0.28 : 0.75),
                  borderRadius: BorderRadius.circular(size * 0.17),
                  border: Border.all(
                    color: tool.color.withValues(alpha: 0.32),
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 1,
            bottom: 0,
            child: Container(
              width: size * 0.78,
              height: size * 0.84,
              decoration: BoxDecoration(
                color: dark ? tool.color.withValues(alpha: 0.2) : tool.tint,
                borderRadius: BorderRadius.circular(size * 0.19),
                border: Border.all(
                  color: tool.color.withValues(alpha: dark ? 0.35 : 0.25),
                  width: 1,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(tool.icon, size: size * 0.46, color: tool.color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact gold badge used to mark Pro-only tools.
class ProBadge extends StatelessWidget {
  const ProBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 6,
        vertical: compact ? 1.5 : 2,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFD666), Color(0xFFF0B13B)],
        ),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: const Color(0xFFD3941F).withValues(alpha: 0.45),
          width: 0.5,
        ),
      ),
      child: Text(
        'PRO',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: compact ? 8.5 : 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          height: 1.1,
          color: const Color(0xFF4A3200),
        ),
      ),
    );
  }
}

class FileTypeBadge extends StatelessWidget {
  const FileTypeBadge({super.key, required this.extension, this.size = 46});

  final String extension;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ext = extension.toLowerCase();
    final c = context.colors;
    final isPdf = ext == 'pdf';
    final image = const [
      'jpg',
      'jpeg',
      'png',
      'gif',
      'webp',
      'bmp',
      'heic',
      'tif',
      'tiff',
    ].contains(ext);
    final Color color;
    if (isPdf) {
      color = const Color(0xFFE5484D);
    } else if (image) {
      color = const Color(0xFF7A73F0);
    } else if (const ['doc', 'docx'].contains(ext)) {
      color = const Color(0xFF4C7FE0);
    } else if (const ['xls', 'xlsx'].contains(ext)) {
      color = const Color(0xFF2FA36B);
    } else if (const ['ppt', 'pptx'].contains(ext)) {
      color = const Color(0xFFEB7A3A);
    } else {
      color = c.textSecondary;
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      alignment: Alignment.center,
      child: ext.length <= 4 && ext.isNotEmpty
          ? Text(
              ext.toUpperCase(),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: size * (ext.length >= 4 ? 0.26 : 0.3),
                fontWeight: FontWeight.w800,
                color: color,
              ),
            )
          : Icon(
              Icons.insert_drive_file_rounded,
              color: color,
              size: size * 0.5,
            ),
    );
  }
}
