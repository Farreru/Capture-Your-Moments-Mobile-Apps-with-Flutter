import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class MomentImage extends StatelessWidget {
  const MomentImage({
    super.key,
    this.photoPath,
    this.photoUrl,
    this.borderRadius = 12,
    this.fit = BoxFit.cover,
  });

  final String? photoPath;
  final String? photoUrl;
  final double borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final extra = AppTheme.extraOf(context);

    Widget content;
    if (photoPath != null && photoPath!.isNotEmpty && File(photoPath!).existsSync()) {
      content = Image.file(
        File(photoPath!),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _placeholder(colorScheme, extra, Icons.broken_image_outlined),
      );
    } else if (photoUrl != null && photoUrl!.isNotEmpty) {
      content = Image.network(
        photoUrl!,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            color: extra.softSurface,
            alignment: Alignment.center,
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                value: progress.expectedTotalBytes != null
                    ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                    : null,
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => _placeholder(colorScheme, extra, Icons.image_not_supported_outlined),
      );
    } else {
      content = _placeholder(colorScheme, extra, Icons.photo_camera_outlined);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: content,
    );
  }

  Widget _placeholder(ColorScheme colorScheme, AppExtraColors extra, IconData icon) {
    return Container(
      color: extra.softSurface,
      alignment: Alignment.center,
      child: Icon(icon, size: 32, color: extra.muted),
    );
  }
}
