// lib/core/services/assistive_ball_service.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PinnedPageItem {
  final String id;
  final String title;
  final String subtitle;
  final String routeType;
  final String payload;

  const PinnedPageItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.routeType,
    this.payload = '',
  });

  factory PinnedPageItem.fromJson(Map<String, dynamic> json) {
    return PinnedPageItem(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      subtitle: json['subtitle'] ?? '',
      routeType: json['routeType'] ?? '',
      payload: json['payload'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'routeType': routeType,
      'payload': payload,
    };
  }
}

/// Service global untuk mengelola status Bola Bantuan (Assistive Ball)
/// dan daftar halaman yang disematkan untuk teleport cepat.
class AssistiveBallService extends ChangeNotifier {
  AssistiveBallService._();
  static final AssistiveBallService instance = AssistiveBallService._();

  static const String _enabledKey = 'assistive_ball_enabled';
  static const String _pinnedKey = 'assistive_ball_pinned_pages';
  static const String _ballSizeKey = 'assistive_ball_size';
  static const String _ballIconKey = 'assistive_ball_icon';

  bool _isEnabled = false;
  bool _initialized = false;
  double _ballSize = 52.0;
  String _ballIcon = 'bolt';
  List<PinnedPageItem> _pinnedPages = [];
  PinnedPageItem? _currentPage;

  /// Callback opsional untuk membangun halaman kustom berdasarkan [PinnedPageItem].
  final Map<String, WidgetBuilder Function(PinnedPageItem item)> _routeBuilders = {};
  final Map<String, WidgetBuilder> _sessionRouteBuilders = {};

  bool get isEnabled => _isEnabled;
  double get ballSize => _ballSize;
  String get ballIcon => _ballIcon;
  List<PinnedPageItem> get pinnedPages => List.unmodifiable(_pinnedPages);
  PinnedPageItem? get currentPage => _currentPage;

  void setCurrentPage(PinnedPageItem? page) {
    if (_currentPage?.id == page?.id) return;
    _currentPage = page;
    notifyListeners();
  }

  void setActiveRoute(Route<dynamic>? route) {
    if (route is MaterialPageRoute) {
      final routeName = route.settings.name;
      final id = (routeName != null && routeName.isNotEmpty)
          ? routeName
          : 'route_${route.hashCode}';
      final title = (routeName == '/')
          ? 'Task Master'
          : (routeName != null && routeName.isNotEmpty)
              ? routeName
              : 'Halaman Aplikasi';
      _sessionRouteBuilders[id] = route.builder;
      setCurrentPage(
        PinnedPageItem(
          id: id,
          title: title,
          subtitle: 'Halaman Aplikasi',
          routeType: 'session_route',
          payload: id,
        ),
      );
    }
  }

  void registerRouteBuilder(
    String routeType,
    WidgetBuilder Function(PinnedPageItem item) builder,
  ) {
    _routeBuilders[routeType] = builder;
  }

  WidgetBuilder? getRouteBuilder(PinnedPageItem item) {
    final factory = _routeBuilders[item.routeType];
    if (factory != null) return factory(item);
    return _sessionRouteBuilders[item.id] ?? _sessionRouteBuilders[item.payload];
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    _isEnabled = prefs.getBool(_enabledKey) ?? false;
    _ballSize = (prefs.getDouble(_ballSizeKey) ?? 52.0).clamp(36.0, 76.0);
    _ballIcon = prefs.getString(_ballIconKey) ?? 'bolt';

    final rawPinned = prefs.getString(_pinnedKey);
    if (rawPinned != null && rawPinned.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPinned) as List;
        _pinnedPages = decoded
            .map((e) => PinnedPageItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        _pinnedPages = [];
      }
    }
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (_isEnabled == value) return;
    _isEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  Future<void> setBallSize(double value) async {
    final clamped = value.clamp(36.0, 76.0);
    if (_ballSize == clamped) return;
    _ballSize = clamped;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_ballSizeKey, clamped);
  }

  Future<void> setBallIcon(String value) async {
    final normalized = value.trim().isEmpty ? 'bolt' : value.trim();
    if (_ballIcon == normalized) return;
    _ballIcon = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ballIconKey, normalized);
  }

  bool isPinned(String id) {
    return _pinnedPages.any((item) => item.id == id);
  }

  Future<void> pinPage(PinnedPageItem item) async {
    if (isPinned(item.id)) return;
    _pinnedPages.add(item);
    notifyListeners();
    await _savePinnedPages();
  }

  Future<void> unpinPage(String id) async {
    _pinnedPages.removeWhere((item) => item.id == id);
    notifyListeners();
    await _savePinnedPages();
  }

  Future<void> togglePin(PinnedPageItem item) async {
    if (isPinned(item.id)) {
      await unpinPage(item.id);
    } else {
      await pinPage(item);
    }
  }

  Future<void> reorderPinnedPages(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = _pinnedPages.removeAt(oldIndex);
    _pinnedPages.insert(newIndex, item);
    notifyListeners();
    await _savePinnedPages();
  }

  Future<void> _savePinnedPages() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_pinnedPages.map((e) => e.toJson()).toList());
    await prefs.setString(_pinnedKey, encoded);
  }
}

/// NavigatorObserver untuk mendeteksi halaman aktif secara otomatis
/// sehingga semua halaman dapat disematkan melalui Bola Bantuan.
class AssistiveBallNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    AssistiveBallService.instance.setActiveRoute(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    AssistiveBallService.instance.setActiveRoute(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    AssistiveBallService.instance.setActiveRoute(newRoute);
  }
}
