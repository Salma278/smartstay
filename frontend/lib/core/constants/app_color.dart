//AppColors contient les couleurs utilisées dans l’application, AppTextStyles contient les styles de texte, AppSpacing contient les espacements, AppSpacingInsets contient les EdgeInsets personnalisés, AppRadius contient les BorderRadius personnalisés, et AppShadows contient les BoxShadow personnalisés.
import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFF1E4ED8);
  static const Color background = Color(0xFFF6F6F6);
  static const Color textDark = Color(0xFF202020);
  static const Color textGrey = Color(0xFF7B7B7B);
  static const Color seed = Color(0xFF2563EB);
  static const Color titleDark = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color hint = Color(0xFF9CA3AF);
  static const Color authGradientStart = Color(0xFF002E92);
  static const Color authGradientEnd = Color(0xFF3B82F6);
  static const Color authShadow = Color(0x332563EB);
  static const Color softBorder = Color(0xFFD1D5DB);
  static const Color surfaceAlt = Color(0xFFF8FAFF);
  static const Color surfaceBorder = Color(0xFFE9EEFF);
  static const Color white = Colors.white;
  static const Color black = Colors.black;
  static const Color transparent = Colors.transparent;
  static const Color white70 = Colors.white70;
  static const Color white54 = Colors.white54;
  static const Color white24 = Colors.white24;
  static const Color white10 = Colors.white10;
  static const Color black54 = Colors.black54;
  static const Color black87 = Colors.black87;
  static const Color black12 = Colors.black12;
  static const MaterialColor grey = Colors.grey;
  static const MaterialColor blue = Colors.blue;
  static const MaterialColor red = Colors.red;
  static const MaterialAccentColor redAccent = Colors.redAccent;
  static const MaterialColor green = Colors.green;
  static const MaterialColor amber = Colors.amber;
  static const Color card = Colors.white;
  static const Color surface = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFE5E7EB);
  static const Color error = Color(0xFFEF4444);
  static const Color textPrimary = textDark;
  static const Color textSecondary = textGrey;
  static const Color hex120F172A = Color(0X120F172A);
  static const Color hex14000000 = Color(0X14000000);
  static const Color hex140F172A = Color(0X140F172A);
  static const Color hex22000000 = Color(0X22000000);
  static const Color hex330F172A = Color(0X330F172A);
  static const Color hex332563EB = Color(0X332563EB);
  static const Color hex33DC2626 = Color(0X33DC2626);
  static const Color hexFF002E92 = Color(0XFF002E92);
  static const Color hexFF0EA5E9 = Color(0XFF0EA5E9);
  static const Color hexFF0F172A = Color(0XFF0F172A);
  static const Color hexFF0F7D38 = Color(0XFF0F7D38);
  static const Color hexFF111827 = Color(0XFF111827);
  static const Color hexFF15803D = Color(0XFF15803D);
  static const Color hexFF162746 = Color(0XFF162746);
  static const Color hexFF16A34A = Color(0XFF16A34A);
  static const Color hexFF1B2A49 = Color(0XFF1B2A49);
  static const Color hexFF1D4ED8 = Color(0XFF1D4ED8);
  static const Color hexFF1E293B = Color(0XFF1E293B);
  static const Color hexFF1E40AF = Color(0XFF1E40AF);
  static const Color hexFF1E4ED8 = Color(0XFF1E4ED8);
  static const Color hexFF1EC8FF = Color(0XFF1EC8FF);
  static const Color hexFF1F2937 = Color(0XFF1F2937);
  static const Color hexFF1F9A49 = Color(0XFF1F9A49);
  static const Color hexFF202020 = Color(0XFF202020);
  static const Color hexFF22C55E = Color(0XFF22C55E);
  static const Color hexFF242424 = Color(0XFF242424);
  static const Color hexFF2563EB = Color(0XFF2563EB);
  static const Color hexFF2A477A = Color(0XFF2A477A);
  static const Color hexFF2A64FF = Color(0XFF2A64FF);
  static const Color hexFF2D67E8 = Color(0XFF2D67E8);
  static const Color hexFF2E7D32 = Color(0XFF2E7D32);
  static const Color hexFF2F67E8 = Color(0XFF2F67E8);
  static const Color hexFF2F6BEA = Color(0XFF2F6BEA);
  static const Color hexFF314565 = Color(0XFF314565);
  static const Color hexFF334155 = Color(0XFF334155);
  static const Color hexFF3B82F6 = Color(0XFF3B82F6);
  static const Color hexFF425680 = Color(0XFF425680);
  static const Color hexFF4283F5 = Color(0XFF4283F5);
  static const Color hexFF43B95C = Color(0XFF43B95C);
  static const Color hexFF4584F4 = Color(0XFF4584F4);
  static const Color hexFF475569 = Color(0XFF475569);
  static const Color hexFF4A5C8A = Color(0XFF4A5C8A);
  static const Color hexFF4F8DF7 = Color(0XFF4F8DF7);
  static const Color hexFF64748B = Color(0XFF64748B);
  static const Color hexFF6B7280 = Color(0XFF6B7280);
  static const Color hexFF6D5EF8 = Color(0XFF6D5EF8);
  static const Color hexFF6D7C98 = Color(0XFF6D7C98);
  static const Color hexFF707070 = Color(0XFF707070);
  static const Color hexFF7A859C = Color(0XFF7A859C);
  static const Color hexFF7A89A6 = Color(0XFF7A89A6);
  static const Color hexFF7B7B7B = Color(0XFF7B7B7B);
  static const Color hexFF7C3AED = Color(0XFF7C3AED);
  static const Color hexFF7D8DAB = Color(0XFF7D8DAB);
  static const Color hexFF8392AF = Color(0XFF8392AF);
  static const Color hexFF8796B2 = Color(0XFF8796B2);
  static const Color hexFF95A3BC = Color(0XFF95A3BC);
  static const Color hexFF9A3412 = Color(0XFF9A3412);
  static const Color hexFF9BA8C4 = Color(0XFF9BA8C4);
  static const Color hexFF9CA3AF = Color(0XFF9CA3AF);
  static const Color hexFF9F1239 = Color(0XFF9F1239);
  static const Color hexFFB36B00 = Color(0XFFB36B00);
  static const Color hexFFB91C1C = Color(0XFFB91C1C);
  static const Color hexFFBDCCF2 = Color(0XFFBDCCF2);
  static const Color hexFFBE123C = Color(0XFFBE123C);
  static const Color hexFFBFD0FF = Color(0XFFBFD0FF);
  static const Color hexFFC6D8FF = Color(0XFFC6D8FF);
  static const Color hexFFC7EBD2 = Color(0XFFC7EBD2);
  static const Color hexFFCBD5E1 = Color(0XFFCBD5E1);
  static const Color hexFFD1D5DB = Color(0XFFD1D5DB);
  static const Color hexFFD32F2F = Color(0XFFD32F2F);
  static const Color hexFFD4E0FA = Color(0XFFD4E0FA);
  static const Color hexFFD4E2FF = Color(0XFFD4E2FF);
  static const Color hexFFD5E0FA = Color(0XFFD5E0FA);
  static const Color hexFFD5E1FA = Color(0XFFD5E1FA);
  static const Color hexFFD6DCE8 = Color(0XFFD6DCE8);
  static const Color hexFFD6E2FF = Color(0XFFD6E2FF);
  static const Color hexFFD6E4FF = Color(0XFFD6E4FF);
  static const Color hexFFD8E3FF = Color(0XFFD8E3FF);
  static const Color hexFFD9E4FF = Color(0XFFD9E4FF);
  static const Color hexFFD9E5FF = Color(0XFFD9E5FF);
  static const Color hexFFD9E6FF = Color(0XFFD9E6FF);
  static const Color hexFFDC1616 = Color(0XFFDC1616);
  static const Color hexFFDC2626 = Color(0XFFDC2626);
  static const Color hexFFDCE4F7 = Color(0XFFDCE4F7);
  static const Color hexFFDCE5F2 = Color(0XFFDCE5F2);
  static const Color hexFFDCE6FF = Color(0XFFDCE6FF);
  static const Color hexFFDCE7FF = Color(0XFFDCE7FF);
  static const Color hexFFDCFCE7 = Color(0XFFDCFCE7);
  static const Color hexFFDDE6FF = Color(0XFFDDE6FF);
  static const Color hexFFDDE7FF = Color(0XFFDDE7FF);
  static const Color hexFFDEE8FF = Color(0XFFDEE8FF);
  static const Color hexFFDFE8FF = Color(0XFFDFE8FF);
  static const Color hexFFE1E8F7 = Color(0XFFE1E8F7);
  static const Color hexFFE2E7F2 = Color(0XFFE2E7F2);
  static const Color hexFFE2E8F0 = Color(0XFFE2E8F0);
  static const Color hexFFE2EAFF = Color(0XFFE2EAFF);
  static const Color hexFFE3E8F3 = Color(0XFFE3E8F3);
  static const Color hexFFE5E7EB = Color(0XFFE5E7EB);
  static const Color hexFFE5EAF3 = Color(0XFFE5EAF3);
  static const Color hexFFE5EAF6 = Color(0XFFE5EAF6);
  static const Color hexFFE6F0FF = Color(0XFFE6F0FF);
  static const Color hexFFE7ECF3 = Color(0XFFE7ECF3);
  static const Color hexFFE7ECF5 = Color(0XFFE7ECF5);
  static const Color hexFFE7EDF7 = Color(0XFFE7EDF7);
  static const Color hexFFE8EDF7 = Color(0XFFE8EDF7);
  static const Color hexFFE8EEFF = Color(0XFFE8EEFF);
  static const Color hexFFE8EFFF = Color(0XFFE8EFFF);
  static const Color hexFFE8F0FF = Color(0XFFE8F0FF);
  static const Color hexFFE9EEFF = Color(0XFFE9EEFF);
  static const Color hexFFE9F0FF = Color(0XFFE9F0FF);
  static const Color hexFFE9F1FF = Color(0XFFE9F1FF);
  static const Color hexFFE9F8EF = Color(0XFFE9F8EF);
  static const Color hexFFEAF0FF = Color(0XFFEAF0FF);
  static const Color hexFFEAF1FF = Color(0XFFEAF1FF);
  static const Color hexFFEAF9EF = Color(0XFFEAF9EF);
  static const Color hexFFEEFAF2 = Color(0XFFEEFAF2);
  static const Color hexFFEF4444 = Color(0XFFEF4444);
  static const Color hexFFEFF6FF = Color(0XFFEFF6FF);
  static const Color hexFFEFFCF4 = Color(0XFFEFFCF4);
  static const Color hexFFF0F4FF = Color(0XFFF0F4FF);
  static const Color hexFFF1F4FF = Color(0XFFF1F4FF);
  static const Color hexFFF1F5F9 = Color(0XFFF1F5F9);
  static const Color hexFFF1F5FF = Color(0XFFF1F5FF);
  static const Color hexFFF2F4F8 = Color(0XFFF2F4F8);
  static const Color hexFFF2F7FF = Color(0XFFF2F7FF);
  static const Color hexFFF3F6FF = Color(0XFFF3F6FF);
  static const Color hexFFF4E8FF = Color(0XFFF4E8FF);
  static const Color hexFFF4F4F4 = Color(0XFFF4F4F4);
  static const Color hexFFF4F6FB = Color(0XFFF4F6FB);
  static const Color hexFFF59E0B = Color(0XFFF59E0B);
  static const Color hexFFF5F7FB = Color(0XFFF5F7FB);
  static const Color hexFFF6F6F6 = Color(0XFFF6F6F6);
  static const Color hexFFF6F8FC = Color(0XFFF6F8FC);
  static const Color hexFFF7F8FC = Color(0XFFF7F8FC);
  static const Color hexFFF7F9FC = Color(0XFFF7F9FC);
  static const Color hexFFF7F9FD = Color(0XFFF7F9FD);
  static const Color hexFFF7F9FF = Color(0XFFF7F9FF);
  static const Color hexFFF7FAFF = Color(0XFFF7FAFF);
  static const Color hexFFF8FAFC = Color(0XFFF8FAFC);
  static const Color hexFFF8FAFE = Color(0XFFF8FAFE);
  static const Color hexFFF8FAFF = Color(0XFFF8FAFF);
  static const Color hexFFF8FBFF = Color(0XFFF8FBFF);
  static const Color hexFFF9FBFF = Color(0XFFF9FBFF);
  static const Color hexFFFCA5A5 = Color(0XFFFCA5A5);
  static const Color hexFFFCD34D = Color(0XFFFCD34D);
  static const Color hexFFFDA4AF = Color(0XFFFDA4AF);
  static const Color hexFFFEE2E2 = Color(0XFFFEE2E2);
  static const Color hexFFFF5B5B = Color(0XFFFF5B5B);
  static const Color hexFFFFB800 = Color(0XFFFFB800);
  static const Color hexFFFFC94D = Color(0XFFFFC94D);
  static const Color hexFFFFD18B = Color(0XFFFFD18B);
  static const Color hexFFFFEDD5 = Color(0XFFFFEDD5);
  static const Color hexFFFFF0F0 = Color(0XFFFFF0F0);
  static const Color hexFFFFF1F2 = Color(0XFFFFF1F2);
  static const Color hexFFFFF3D6 = Color(0XFFFFF3D6);
  static const Color hexFFFFF4DE = Color(0XFFFFF4DE);
  static const Color hexFFFFF4E5 = Color(0XFFFFF4E5);
  static const Color hexFFFFF6E6 = Color(0XFFFFF6E6);
  static const Color hexFFFFF7E6 = Color(0XFFFFF7E6);
}

class AppTextStyles extends TextStyle {
  const AppTextStyles.style({
    super.inherit,
    super.color,
    super.backgroundColor,
    super.fontSize,
    super.fontWeight,
    super.fontStyle,
    super.letterSpacing,
    super.wordSpacing,
    super.textBaseline,
    super.height,
    super.leadingDistribution,
    super.locale,
    super.foreground,
    super.background,
    super.shadows,
    super.fontFeatures,
    super.fontVariations,
    super.decoration,
    super.decorationColor,
    super.decorationStyle,
    super.decorationThickness,
    super.debugLabel,
    super.fontFamily,
    super.fontFamilyFallback,
    super.package,
    super.overflow,
  });

  static const TextStyle title = AppTextStyles.style(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textDark,
  );

  static const TextStyle body = AppTextStyles.style(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textGrey,
  );

  static const TextStyle button = AppTextStyles.style(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.white,
  );
}

class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}

class AppSpacingInsets extends EdgeInsets {
  const AppSpacingInsets.all(super.value) : super.all();
  const AppSpacingInsets.symmetric({super.vertical = 0, super.horizontal = 0})
    : super.symmetric();
  const AppSpacingInsets.only({
    super.left = 0,
    super.top = 0,
    super.right = 0,
    super.bottom = 0,
  }) : super.only();
  const AppSpacingInsets.fromLTRB(
    super.left,
    super.top,
    super.right,
    super.bottom,
  ) : super.fromLTRB();

  static const AppSpacingInsets zero = AppSpacingInsets.all(0);
}

class AppRadius extends BorderRadius {
  AppRadius.circular(double radius)
    : super.all(Radius.elliptical(radius, radius));

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
}

class AppShadows extends BoxShadow {
  const AppShadows.custom({
    super.color = AppColors.hex14000000,
    super.offset = Offset.zero,
    super.blurRadius = 0,
    super.spreadRadius = 0,
    super.blurStyle = BlurStyle.normal,
  });

  static const BoxShadow sm = BoxShadow(
    color: AppColors.hex14000000,
    blurRadius: 8,
    offset: Offset(0, 2),
  );

  static const BoxShadow md = BoxShadow(
    color: AppColors.hex22000000,
    blurRadius: 16,
    offset: Offset(0, 6),
  );
}
