/// The platform interface of the revfox plugin: the types every platform
/// shares, and [RevFoxPlatform], which each platform implements.
///
/// Apps use `package:revfox` instead; this package is for platform
/// implementations.
library;

export 'src/configuration.dart';
export 'src/customer.dart';
export 'src/errors.dart';
export 'src/logging.dart';
export 'src/method_channel_revfox.dart';
export 'src/products.dart';
export 'src/purchase.dart';
export 'src/revfox_platform.dart';
export 'src/store.dart';
export 'src/version.dart';
