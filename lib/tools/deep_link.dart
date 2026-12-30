String routePathFromAppLink(Uri uri) {
  final isWebLink = uri.scheme == 'http' || uri.scheme == 'https';
  final rawPath = isWebLink ? uri.path : '${uri.host}${uri.path}';
  if (rawPath.isEmpty) return '/';
  final path = rawPath.startsWith('/') ? rawPath : '/$rawPath';
  return path.replaceAll(RegExp('/+'), '/');
}
