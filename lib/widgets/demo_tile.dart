import 'package:flutter/material.dart';

Widget demoTile(int index) {
  return Card(
    child: ListTile(
      leading: CircleAvatar(child: Text('${index + 1}')),
      title: Text('Demo item ${index + 1}'),
      subtitle: const Text(
        'Example description text to show scrollable content.',
      ),
    ),
  );
}
