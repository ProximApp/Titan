import 'package:qlevar_router/qlevar_router.dart';

const String _fallbackPath = '/__deep_link_fallback__';

QRoute withDeepLinkFallback(QRoute route) {
  final children = route.children;
  if (children == null || children.isEmpty) {
    return route.copyWith(
      children: [
        QRoute(
          path: _fallbackPath,
          builder: route.builder!,
          middleware: route.middleware,
        ),
      ],
    );
  }
  return route.copyWith(
    children: children.map(withDeepLinkFallback).toList(),
  );
}
