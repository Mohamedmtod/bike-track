import 'package:flutter/material.dart';

/// User-defined workout category (e.g., Push, Pull, Legs, Upper, Lower).
/// Categories exist independently from exercises via a many-to-many relation.
class WorkoutCategory {
  final String id;
  final String name;
  final int colorValue;
  final int sortOrder;
  final DateTime createdAt;

  const WorkoutCategory({
    required this.id,
    required this.name,
    required this.colorValue,
    this.sortOrder = 0,
    required this.createdAt,
  });

  /// Built-in palette of vibrant, OLED-friendly category colors.
  static const List<int> paletteColors = [
    0xFF00E5FF, // Electric Cyan
    0xFFCCFF00, // Cyber Lime
    0xFFFF9500, // Neon Amber
    0xFFAF52DE, // Vivid Violet
    0xFFFF3B30, // Coral Red
    0xFF30D158, // Mint Green
    0xFF0A84FF, // Bright Blue
    0xFFFFCC00, // Solar Yellow
    0xFFFF2D55, // Hot Pink
    0xFF64D2FF, // Sky Blue
  ];

  Color get color => Color(colorValue);

  factory WorkoutCategory.fromMap(Map<String, dynamic> map) {
    return WorkoutCategory(
      id: map['id'] as String,
      name: map['name'] as String,
      colorValue: (map['color_value'] as int?) ?? paletteColors.first,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'color_value': colorValue,
      'sort_order': sortOrder,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }

  WorkoutCategory copyWith({
    String? id,
    String? name,
    int? colorValue,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return WorkoutCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

