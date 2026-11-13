import 'package:flutter/material.dart';

/// Shown inside a main button while its action runs, so the button keeps its size.
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5));
}
