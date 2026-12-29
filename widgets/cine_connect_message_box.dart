import 'package:flutter/material.dart';

/// The four message styles used by Cine Connect's in-app feedback UI.
enum CineConnectMessageType { success, error, warning, information }

/// A reusable, accessible message card for transient in-app feedback.
///
/// Use [show] instead of constructing a SnackBar at individual call sites:
/// CineConnectMessageBox.show(
///   context,
///   title: 'Profile saved',
///   message: 'Your changes are now visible on your profile.',
///   type: CineConnectMessageType.success,
/// );
class CineConnectMessageBox extends StatelessWidget {
  const CineConnectMessageBox({
    super.key,
    this.title,
    required this.message,
    this.type = CineConnectMessageType.information,
  });

  final String? title;
  final String message;
  final CineConnectMessageType type;

  Color get _accent {
    switch (type) {
      case CineConnectMessageType.success:
        return const Color(0xFF55D6A0);
      case CineConnectMessageType.error:
        return const Color(0xFFFF6B78);
      case CineConnectMessageType.warning:
        return const Color(0xFFFFC45C);
      case CineConnectMessageType.information:
        return const Color(0xFFB987FF);
    }
  }

  IconData get _icon {
    switch (type) {
      case CineConnectMessageType.success:
        return Icons.check_circle_rounded;
      case CineConnectMessageType.error:
        return Icons.error_rounded;
      case CineConnectMessageType.warning:
        return Icons.warning_amber_rounded;
      case CineConnectMessageType.information:
        return Icons.info_rounded;
    }
  }

  static String _defaultTitle(CineConnectMessageType type) {
    switch (type) {
      case CineConnectMessageType.success:
        return 'Success';
      case CineConnectMessageType.error:
        return 'Something went wrong';
      case CineConnectMessageType.warning:
        return 'Please note';
      case CineConnectMessageType.information:
        return 'Cine Connect';
    }
  }

  static void show(
    BuildContext context, {
    String? title,
    required String message,
    CineConnectMessageType type = CineConnectMessageType.information,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: CineConnectMessageBox(
            title: title,
            message: message,
            type: type,
          ),
          duration: duration,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          dismissDirection: DismissDirection.horizontal,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = title ?? _defaultTitle(type);
    return Semantics(
      liveRegion: true,
      container: true,
      label: '${title ?? _defaultTitle(type)}. $message',
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF21182D),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _accent.withOpacity(0.42)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55000000),
              blurRadius: 22,
              offset: Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(15, 14, 14, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.13),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(_icon, color: _accent, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    heading,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFFE3DCEB),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Dismiss message',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              onPressed: () => ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar(),
              icon: const Icon(Icons.close_rounded, color: Color(0xFFBEB2C9), size: 18),
            ),
          ],
        ),
      ),
    );
  }
}
