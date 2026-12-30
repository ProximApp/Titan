import 'package:web/web.dart';

/// Loads the application again from its root, and not from the current page,
/// which may be the one asking to reload.
void reloadApp() => window.location.assign(document.baseURI);
