import 'package:flutter/material.dart';

/// Expense categories. IDs are stable so expenses can reference them.
class Category {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final bool isCustom;

  const Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.isCustom = false,
  });
}
