import 'package:flutter/material.dart';

/// A group's picture: a people icon on a tinted circle, the same size as a profile photo.
class GroupAvatar extends StatelessWidget {
  const GroupAvatar({super.key, this.radius = 24});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.secondaryContainer,
      child: Icon(Icons.groups, size: radius, color: colors.onSecondaryContainer),
    );
  }
}
