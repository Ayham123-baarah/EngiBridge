import 'package:flutter/material.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';

/// Original local category photographs, independent of individual listings.
class EngiCategoryArt extends StatelessWidget {
  const EngiCategoryArt({super.key, required this.name});
  final String name;

  static String kindFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('arduino') || n.contains('microcontroller') || n.contains('board')) return 'board';
    if (n.contains('sensor')) return 'sensor';
    if (n.contains('motor') && n.contains('driver')) return 'driver';
    if (n.contains('motor') || n.contains('actuator')) return 'motor';
    if (n.contains('power') || n.contains('batter')) return 'power';
    if (n.contains('communication') || n.contains('wireless')) return 'radio';
    if (n.contains('display') || n.contains('input')) return 'display';
    if (n.contains('wire') || n.contains('connector')) return 'wire';
    if (n.contains('mechanical')) return 'mechanical';
    if (n.contains('electronic') || n.contains('passive')) return 'electronic';
    return 'other';
  }

  static String? assetFor(String name) {
    final kind = kindFor(name);
    if (kind == 'other') return null;
    final file = name.trim().toLowerCase() == 'arduino' ? 'arduino' : kind;
    return 'assets/brand/category-$file.webp';
  }

  @override
  Widget build(BuildContext context) {
    final asset = assetFor(name);
    final fallback = ColoredBox(
      color: EngiColors.surface,
      child: const Center(child: Icon(Icons.memory_outlined, color: EngiColors.muted, size: 32)),
    );
    return ExcludeSemantics(child: EngiHover(scale: 1.045,
      child: asset == null ? fallback : Image.asset(
        asset, fit: BoxFit.cover, width: double.infinity, height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      ),
    ));
  }
}
