import 'package:flutter/material.dart';

const Color red = Color(0xFF9b1c2e);
const Color black = Colors.black;
const Color white = Colors.white;
const Color unselectedColor = Color(0xffCCCCCC);
const Color backgroundColor = Color(0xff020303);
const Color appbarBackgroundColor = Color(0xFF0A0F25);
const Color customBlueColor = Color(0xFF00CCFF);
const Color green = Colors.green;

Color getColorWithOpacity(Color colors, double val) {
  return colors.withValues(alpha: val);
}
