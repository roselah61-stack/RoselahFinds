import 'package:material_ui/material_ui.dart';

/// 4px base grid from the design system.
class Gap {
  Gap._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const section = 28.0;
  static const page = 16.0;
}

class Radii {
  Radii._();
  static const sm = 6.0;
  static const base = 10.0;
  static const md = 12.0; // thumbnails, inputs
  static const lg = 16.0; // cards
  static const xl = 24.0; // hero banners
  static const full = 999.0; // pills

  static BorderRadius circular(double r) => BorderRadius.circular(r);
}

class Motion {
  Motion._();
  static const stateChange = Duration(milliseconds: 120);
  static const surfaceEnter = Duration(milliseconds: 240);
  static const surfaceExit = Duration(milliseconds: 160);
  static const enterCurve = Cubic(0.2, 0, 0, 1);
}
