import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String formatBytes(num bytes) {
  if (bytes < 1024) return '${bytes.round()} B';
  if (bytes < 1024 * 1024) {
    final kb = bytes / 1024;
    return '${kb == kb.roundToDouble() ? kb.round() : kb.toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    final mb = bytes / (1024 * 1024);
    return '${mb == mb.roundToDouble() ? mb.round() : mb.toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1000000000).toStringAsFixed(1)} GB';
}

String formatDateTime(DateTime dt) =>
    DateFormat('MMM d, y, h:mm:ss a').format(dt);

String formatDate(DateTime dt) => DateFormat('MMM d, y').format(dt);

String fileExtension(String path) {
  final name = path.split('/').last;
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

String fileBaseName(String path) {
  final name = path.split('/').last;
  final dot = name.lastIndexOf('.');
  if (dot <= 0) return name;
  return name.substring(0, dot);
}

String fileDisplayName(String path) => path.split('/').last;

String sanitizeFileName(String name) {
  var cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\[\]]'), '_').trim();
  cleaned = cleaned.replaceAll(RegExp(r'_+'), '_');
  final dotIndex = cleaned.lastIndexOf('.');
  if (dotIndex > 0 && cleaned[dotIndex - 1] == '_') {
    cleaned = cleaned.replaceRange(dotIndex - 1, dotIndex, '');
  }
  return cleaned.isEmpty ? 'document' : cleaned;
}

String truncateMiddle(String value, {int max = 16}) {
  if (value.length <= max) return value;
  final keep = max - 3;
  final left = (keep / 2).ceil();
  final right = keep ~/ 2;
  return '${value.substring(0, left)}...${value.substring(value.length - right)}';
}

Color parseHexColor(String hex, {Color fallback = Colors.black}) {
  var s = hex.replaceAll('#', '').trim();
  if (s.length == 3) {
    s = s.split('').map((c) => '$c$c').join();
  }
  final value = int.tryParse(s, radix: 16);
  if (value == null) return fallback;
  if (s.length == 6) return Color(0xFF000000 | value);
  if (s.length == 8) return Color(value);
  return fallback;
}

String colorToHex(Color color) {
  final r = (color.r * 255).round();
  final g = (color.g * 255).round();
  final b = (color.b * 255).round();
  String h(int v) => v.toRadixString(16).padLeft(2, '0');
  return '#${h(r)}${h(g)}${h(b)}'.toUpperCase();
}

String formatPageList(List<int> pages) {
  if (pages.isEmpty) return '';
  final sorted = [...pages]..sort();
  final parts = <String>[];
  var start = sorted.first;
  var prev = sorted.first;
  for (var i = 1; i < sorted.length; i++) {
    final p = sorted[i];
    if (p == prev) continue;
    if (p == prev + 1) {
      prev = p;
      continue;
    }
    parts.add(start == prev ? '$start' : '$start-$prev');
    start = p;
    prev = p;
  }
  parts.add(start == prev ? '$start' : '$start-$prev');
  return parts.join(', ');
}
