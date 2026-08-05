import 'package:flutter/material.dart';

/// Registry for future Flutter-side feature plugins.
///
/// Each plugin can provide:
///   - A widget to render in navigation
///   - A route name for navigation
///   - An icon for the menu
///
/// New screens (QR scan, RFID, etc.) register here and are
/// automatically picked up by the navigation shell.
class PluginEntry {
  final String name;
  final String route;
  final IconData icon;
  final WidgetBuilder builder;
  final List<String> allowedRoles;
  final int order;

  const PluginEntry({
    required this.name,
    required this.route,
    required this.icon,
    required this.builder,
    this.allowedRoles = const ['admin', 'teacher', 'student'],
    this.order = 50,
  });
}

class PluginRegistry {
  static final List<PluginEntry> _entries = [];

  static void register(PluginEntry entry) {
    _entries.add(entry);
    _entries.sort((a, b) => a.order.compareTo(b.order));
  }

  static List<PluginEntry> get entries => List.unmodifiable(_entries);

  static List<PluginEntry> entriesForRole(String role) {
    return _entries.where((e) => e.allowedRoles.contains(role)).toList();
  }

  static WidgetBuilder? getBuilder(String route) {
    final match = _entries.where((e) => e.route == route);
    return match.isNotEmpty ? match.first.builder : null;
  }
}
