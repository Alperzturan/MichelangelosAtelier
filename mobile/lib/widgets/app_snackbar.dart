import 'package:flutter/material.dart';

/// Uygulama genelinde tutarlı, yüzen (floating) ve ikonlu SnackBar bildirimleri sunar.
class AppSnackBar {
  AppSnackBar._();

  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) =>
      showSuccessOn(
        ScaffoldMessenger.of(context),
        message,
        duration: duration,
        action: action,
      );

  static void showSuccessOn(
    ScaffoldMessengerState messenger,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    _showOn(
      messenger,
      message: message,
      backgroundColor: const Color(0xFF5D4037),
      icon: Icons.check_circle_outline_rounded,
      duration: duration,
      action: action,
    );
  }

  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) =>
      showErrorOn(
        ScaffoldMessenger.of(context),
        message,
        duration: duration,
        action: action,
      );

  static void showErrorOn(
    ScaffoldMessengerState messenger,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    _showOn(
      messenger,
      message: message,
      backgroundColor: const Color(0xFFC62828),
      icon: Icons.error_outline_rounded,
      duration: duration,
      action: action,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) =>
      showInfoOn(
        ScaffoldMessenger.of(context),
        message,
        duration: duration,
        action: action,
      );

  static void showInfoOn(
    ScaffoldMessengerState messenger,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    _showOn(
      messenger,
      message: message,
      backgroundColor: const Color(0xFF3E2723),
      icon: Icons.info_outline_rounded,
      duration: duration,
      action: action,
    );
  }

  static void _showOn(
    ScaffoldMessengerState messenger, {
    required String message,
    required Color backgroundColor,
    required IconData icon,
    required Duration duration,
    SnackBarAction? action,
  }) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: backgroundColor,
        duration: duration,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
              ),
            ),
          ],
        ),
        action: action,
      ),
    );
  }
}
