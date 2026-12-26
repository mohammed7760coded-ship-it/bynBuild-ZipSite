import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import '../models/project_models.dart';

class ZipAnalyzer {
  static String sanitizeRepoName(String raw) {
    var cleaned = raw.trim().toLowerCase();
    cleaned = cleaned.replaceAll(RegExp(r'\.zip$', caseSensitive: false), '');
    cleaned = cleaned.replaceAll(RegExp(r'[^a-z0-9-_]+'), '-');
    cleaned = cleaned.replaceAll(RegExp(r'-+'), '-');
    cleaned = cleaned.replaceAll(RegExp(r'^-+|-+$'), '');
    if (cleaned.isEmpty) {
      cleaned = 'zipsite-${DateTime.now().millisecondsSinceEpoch % 100000}';
    }
    return cleaned;
  }

  static DetectedProject analyzeZipBytes(List<int> zipBytes, String fileName) {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final rawFiles = <String, List<int>>{};

    for (final entry in archive) {
      if (!entry.isFile) continue;
      final normalized = entry.name.replaceAll('\\', '/');
      if (normalized.contains('__MACOSX/') ||
          normalized.contains('/.git/') ||
          normalized.startsWith('.git/') ||
          normalized.contains('node_modules/') ||
          normalized.endsWith('.DS_Store')) {
        continue;
      }
      final bytes = entry.content as List<int>;
      rawFiles[normalized] = bytes;
    }

    if (rawFiles.isEmpty) {
      throw Exception('ملف ZIP فارغ أو لا يحتوي على ملفات صالحة');
    }

    // Strip common single root folder if all files share it
    final strippedFiles = _stripCommonRoot(rawFiles);

    var totalBytes = 0;
    for (final b in strippedFiles.values) {
      totalBytes += b.length;
    }

    // Check for project.json
    bool hasProjectJson = false;
    String? type;
    String? language;
    String? entryPoint;
    int? port;
    bool needsDb = false;
    String suggestedName = sanitizeRepoName(fileName);

    final pjEntry = strippedFiles.entries.where(
      (e) => e.key.toLowerCase() == 'project.json',
    );
    if (pjEntry.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(pjEntry.first.value));
        if (decoded is Map<String, dynamic>) {
          hasProjectJson = true;
          if (decoded['name'] is String && (decoded['name'] as String).isNotEmpty) {
            suggestedName = sanitizeRepoName(decoded['name'] as String);
          }
          if (decoded['type'] is String) type = (decoded['type'] as String).toLowerCase();
          if (decoded['language'] is String) language = decoded['language'] as String;
          if (decoded['entry_point'] is String) entryPoint = decoded['entry_point'] as String;
          if (decoded['port'] is int) port = decoded['port'] as int;
          if (decoded['needs_db'] is bool) needsDb = decoded['needs_db'] as bool;
        }
      } catch (_) {}
    }

    final lowerNames = strippedFiles.keys.map((k) => k.toLowerCase()).toSet();
    final hasIndexHtml = lowerNames.contains('index.html');
    final hasPackageJson = lowerNames.contains('package.json');
    final hasViteConfig = lowerNames.any((n) => n.startsWith('vite.config.'));
    final hasDockerfile = lowerNames.contains('dockerfile');
    final hasRequirements = lowerNames.contains('requirements.txt');
    final hasComposer = lowerNames.contains('composer.json');
    final hasPhp = lowerNames.any((n) => n.endsWith('.php'));
    final hasPy = lowerNames.any((n) => n.endsWith('.py'));

    bool hasViteOrReact = hasViteConfig;
    if (!hasViteOrReact && hasPackageJson) {
      try {
        final pkgStr = utf8.decode(strippedFiles.entries.firstWhere((e) => e.key.toLowerCase() == 'package.json').value);
        if (pkgStr.contains('"vite"') || pkgStr.contains('"react-scripts"')) {
          hasViteOrReact = true;
        }
      } catch (_) {}
    }

    if (type == null || type.isEmpty) {
      if (hasIndexHtml && !hasPhp && !hasPy && !hasRequirements && !hasComposer && !hasDockerfile) {
        type = 'static';
        language ??= hasViteOrReact ? 'React / Vite' : 'HTML / CSS / JS';
        entryPoint ??= 'index.html';
      } else if (hasViteOrReact && !hasPhp && !hasPy && !hasRequirements) {
        type = 'static';
        language ??= 'React / Vite';
        entryPoint ??= 'index.html';
      } else if (hasPhp || hasComposer) {
        type = 'backend';
        language ??= 'PHP';
        entryPoint ??= 'index.php';
      } else if (hasPy || hasRequirements) {
        type = 'backend';
        language ??= 'Python';
        entryPoint ??= 'app.py';
      } else if (hasPackageJson || hasDockerfile) {
        type = 'backend';
        language ??= 'Node.js / Docker';
        entryPoint ??= 'package.json';
      } else {
        type = hasIndexHtml ? 'static' : 'backend';
        language ??= 'Web';
        entryPoint ??= strippedFiles.keys.first;
      }
    }

    return DetectedProject(
      suggestedName: suggestedName,
      type: type,
      language: language ?? 'Web',
      entryPoint: entryPoint ?? 'index.html',
      port: port,
      needsDb: needsDb,
      hasProjectJson: hasProjectJson,
      hasViteOrReact: hasViteOrReact,
      files: strippedFiles,
      totalBytes: totalBytes,
    );
  }

  static Map<String, List<int>> _stripCommonRoot(Map<String, List<int>> files) {
    final segments = files.keys.map((k) => k.split('/')).toList();
    if (segments.isEmpty) return files;
    if (segments.every((s) => s.length > 1 && s.first == segments.first.first)) {
      final prefix = '${segments.first.first}/';
      return {
        for (final e in files.entries)
          if (e.key.startsWith(prefix)) e.key.substring(prefix.length): e.value,
      };
    }
    return files;
  }

  static DetectedProject fromTemplate(SiteTemplate template) {
    final files = <String, List<int>>{};
    var total = 0;
    for (final e in template.files.entries) {
      final bytes = utf8.encode(e.value);
      files[p.normalize(e.key).replaceAll('\\', '/')] = bytes;
      total += bytes.length;
    }
    return DetectedProject(
      suggestedName: sanitizeRepoName('zipsite-${template.id}'),
      type: 'static',
      language: 'HTML / CSS / JS',
      entryPoint: 'index.html',
      port: null,
      needsDb: false,
      hasProjectJson: true,
      hasViteOrReact: false,
      files: files,
      totalBytes: total,
    );
  }
}
