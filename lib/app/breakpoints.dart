/// Window size classes. Layouts adapt per class instead of stretching the
/// phone UI: compact = phone, medium = tablet / small window,
/// expanded = laptop and desktop.
enum WindowClass {
  compact,
  medium,
  expanded;

  static const double mediumFrom = 600;
  static const double expandedFrom = 1000;

  static WindowClass of(double width) => width < mediumFrom
      ? compact
      : width < expandedFrom
      ? medium
      : expanded;
}
