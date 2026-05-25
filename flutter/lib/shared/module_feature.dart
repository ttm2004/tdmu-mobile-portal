import 'package:flutter/material.dart';

class ModuleFeature {
  const ModuleFeature({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.sourcePath,
    this.endpoint,
    this.kind = ModuleFeatureKind.pending,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String sourcePath;
  final String? endpoint;
  final ModuleFeatureKind kind;
}

enum ModuleFeatureKind {
  pending,
  list,
  profile,
  report,
}

