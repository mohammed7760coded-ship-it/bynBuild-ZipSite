class DetectedProject {
  final String suggestedName;
  final String type; // 'static' | 'backend'
  final String language;
  final String entryPoint;
  final int? port;
  final bool needsDb;
  final bool hasProjectJson;
  final bool hasViteOrReact;
  final Map<String, List<int>> files;
  final int totalBytes;

  const DetectedProject({
    required this.suggestedName,
    required this.type,
    required this.language,
    required this.entryPoint,
    required this.port,
    required this.needsDb,
    required this.hasProjectJson,
    required this.hasViteOrReact,
    required this.files,
    required this.totalBytes,
  });

  bool get isStatic => type == 'static';

  String get formattedSize {
    if (totalBytes < 1024) return '$totalBytes B';
    if (totalBytes < 1024 * 1024) {
      return '${(totalBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(totalBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class DeployedSite {
  final String repoName;
  final String owner;
  final String defaultBranch;
  final String? liveUrl;
  final String htmlUrl;
  final String description;
  final bool hasPages;
  final DateTime? updatedAt;

  const DeployedSite({
    required this.repoName,
    required this.owner,
    required this.defaultBranch,
    required this.liveUrl,
    required this.htmlUrl,
    required this.description,
    required this.hasPages,
    required this.updatedAt,
  });

  String get effectiveUrl => liveUrl ?? 'https://$owner.github.io/$repoName/';
}

enum StepStateType { pending, running, done, error }

class DeployStep {
  final String titleAr;
  final String titleEn;
  StepStateType state;
  String? detail;

  DeployStep({
    required this.titleAr,
    required this.titleEn,
    this.state = StepStateType.pending,
    this.detail,
  });
}

class SiteTemplate {
  final String id;
  final String titleAr;
  final String titleEn;
  final String descAr;
  final String descEn;
  final String tag;
  final Map<String, String> files;

  const SiteTemplate({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.descAr,
    required this.descEn,
    required this.tag,
    required this.files,
  });
}
