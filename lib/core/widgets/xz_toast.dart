import 'package:flutter/material.dart';

void showXzToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, textAlign: TextAlign.center),
      duration: const Duration(milliseconds: 1800),
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
    ),
  );
}
