import 'package:flutter/material.dart';
import 'package:jud_e15/utils/font_utils.dart';

class CustomText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final Color? color;
  final double? fontSize;
  final FontWeight? fontWeight;

  const CustomText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
    this.fontSize,
    this.fontWeight,
  });

  // نصوص جاهزة بأنماط مختلفة
  const CustomText.heading1(
    this.text, {
    super.key,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
  }) : style = FontUtils.heading1,
        fontSize = null,
        fontWeight = null;

  const CustomText.heading2(
    this.text, {
    super.key,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
  }) : style = FontUtils.heading2,
        fontSize = null,
        fontWeight = null;

  const CustomText.heading3(
    this.text, {
    super.key,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
  }) : style = FontUtils.heading3,
        fontSize = null,
        fontWeight = null;

  const CustomText.bodyLarge(
    this.text, {
    super.key,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
  }) : style = FontUtils.bodyLarge,
        fontSize = null,
        fontWeight = null;

  const CustomText.bodyMedium(
    this.text, {
    super.key,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
  }) : style = FontUtils.bodyMedium,
        fontSize = null,
        fontWeight = null;

  const CustomText.bodySmall(
    this.text, {
    super.key,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
  }) : style = FontUtils.bodySmall,
        fontSize = null,
        fontWeight = null;

  const CustomText.caption(
    this.text, {
    super.key,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.color,
  }) : style = FontUtils.caption,
        fontSize = null,
        fontWeight = null;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: style ?? FontUtils.getCustomStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
      ),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
