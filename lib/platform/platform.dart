// Platform adapter entry point. Web builds (dart.library.js_interop) get the
// browser adapters; every other target gets the native ones. Shared code only
// imports this file, never the native/ or web/ folders directly.
export 'native/platform_native.dart'
    if (dart.library.js_interop) 'web/platform_web.dart';
