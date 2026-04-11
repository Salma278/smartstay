import 'package:flutter/material.dart';

class AppHorizontalList extends StatelessWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final EdgeInsetsGeometry? padding;
  final Widget Function(BuildContext context, int index)? separatorBuilder;
  final double height;

  const AppHorizontalList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    this.padding,
    this.separatorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final list = separatorBuilder != null
        ? ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: padding,
            itemCount: itemCount,
            itemBuilder: itemBuilder,
            separatorBuilder: separatorBuilder!,
          )
        : ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: padding,
            itemCount: itemCount,
            itemBuilder: itemBuilder,
          );

    return SizedBox(
      height: height,
      child: list,
    );
  }
}
