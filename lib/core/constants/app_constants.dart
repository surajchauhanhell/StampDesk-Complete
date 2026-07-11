import 'package:flutter/material.dart';

class AppConstants {
  const AppConstants._();

  static const appName = 'StampDesk';
  static const tagline = 'Stamp Documents in Seconds';

  static const primary = Color(0xFF0057FF);
  static const secondary = Color(0xFF2D3748);
  static const background = Color(0xFFF5F7FB);
  static const accent = Color(0xFF4F8CFF);
  static const success = Color(0xFF138A36);
  static const danger = Color(0xFFE23636);
  static const warning = Color(0xFFB56A00);
  static const radius = 18.0;

  static const categories = [
    'Official',
    'Approved',
    'Rejected',
    'Paid',
    'Received',
    'Custom',
  ];

  static const quickText = [
    'Approved',
    'Urgent',
    'Confidential',
    'Paid',
    'Internal Use',
    'Received',
  ];
}
