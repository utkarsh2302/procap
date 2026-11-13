import 'package:flutter/material.dart';

void main() {
  runApp(const ProCapApp());
}

class ProCapApp extends StatelessWidget {
  const ProCapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'ProCap',
      home: Scaffold(body: Center(child: Text('ProCap'))),
    );
  }
}
