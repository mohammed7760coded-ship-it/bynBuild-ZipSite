import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/project_models.dart';

class DeviceFlowSession {
  final String deviceCode;
  final String userCode;
  final String verificationUri;
  final int interval;
  final int expiresIn;

  DeviceFlowSession({
    required this.deviceCode,
    required this.userCode,
    required this.verificationUri,
    required this.interval,
    required this.expiresIn,
  });
}

class GitHubUser {
  final String login;
  final String? avatarUrl;
  final String? name;

  GitHubUser({required this.login, this.avatarUrl, this.name});
}

class GitHubService {
  static const _apiBase = 'https://api.github.com';

  static Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'Content-Type': 'application/json',
      };

  static Future<DeviceFlowSession> startDeviceFlow() async {
    if (AppConfig.githubClientId.trim().isEmpty) {
      throw Exception('MISSING_CLIENT_ID');
    }
    final res = await http.post(
      Uri.parse('https://github.com/login/device/code'),
      headers: {'Accept': 'application/json'},
      body: {
        'client_id': AppConfig.githubClientId.trim(),
        'scope': 'repo delete_repo',
      },
    );
    if (res.statusCode != 200) {
      throw Exception('تعذّر بدء تسجيل الدخول (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return DeviceFlowSession(
      deviceCode: data['device_code'] as String,
      userCode: data['user_code'] as String,
      verificationUri: data['verification_uri'] as String,
      interval: (data['interval'] as int?) ?? 5,
      expiresIn: (data['expires_in'] as int?) ?? 900,
    );
  }

  static Future<String?> pollDeviceToken(String deviceCode) async {
    final res = await http.post(
      Uri.parse('https://github.com/login/oauth/access_token'),
      headers: {'Accept': 'application/json'},
      body: {
        'client_id': AppConfig.githubClientId.trim(),
        'device_code': deviceCode,
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
      },
    );
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (data['access_token'] is String) {
      return data['access_token'] as String;
    }
    final error = data['error'] as String?;
    if (error == 'authorization_pending' || error == 'slow_down') {
      return null;
    }
    throw Exception(data['error_description'] ?? error ?? 'فشل التحقق');
  }

  static Future<GitHubUser> getUser(String token) async {
    final res = await http.get(
      Uri.parse('$_apiBase/user'),
      headers: _headers(token),
    );
    if (res.statusCode == 401) {
      throw Exception('الرمز غير صالح أو منتهي الصلاحية');
    }
    if (res.statusCode != 200) {
      throw Exception('تعذّر جلب بيانات الحساب (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return GitHubUser(
      login: data['login'] as String,
      avatarUrl: data['avatar_url'] as String?,
      name: data['name'] as String?,
    );
  }

  static Future<List<DeployedSite>> listSites(
    String token,
    String owner,
    Set<String> trackedRepos,
  ) async {
    final res = await http.get(
      Uri.parse('$_apiBase/user/repos?per_page=100&sort=updated&affiliation=owner'),
      headers: _headers(token),
    );
    if (res.statusCode != 200) {
      throw Exception('تعذّر جلب المشاريع (${res.statusCode})');
    }
    final list = jsonDecode(res.body) as List<dynamic>;
    final sites = <DeployedSite>[];
    for (final item in list) {
      final m = item as Map<String, dynamic>;
      final name = m['name'] as String;
      final hasPages = (m['has_pages'] as bool?) ?? false;
      final desc = (m['description'] as String?) ?? '';
      if (hasPages || trackedRepos.contains(name) || desc.contains('ZipSite')) {
        sites.add(
          DeployedSite(
            repoName: name,
            owner: owner,
            defaultBranch: (m['default_branch'] as String?) ?? 'main',
            liveUrl: hasPages ? 'https://$owner.github.io/$name/' : null,
            htmlUrl: m['html_url'] as String,
            description: desc,
            hasPages: hasPages,
            updatedAt: DateTime.tryParse((m['updated_at'] as String?) ?? ''),
          ),
        );
      }
    }
    return sites;
  }

  static Future<String> ensureRepo(
    String token,
    String owner,
    String repoName, {
    required bool isUpdate,
    String description = 'Deployed with ZipSite',
  }) async {
    final check = await http.get(
      Uri.parse('$_apiBase/repos/$owner/$repoName'),
      headers: _headers(token),
    );
    if (check.statusCode == 200) {
      final data = jsonDecode(check.body) as Map<String, dynamic>;
      return (data['default_branch'] as String?) ?? 'main';
    }
    if (isUpdate && check.statusCode == 404) {
      throw Exception('المستودع غير موجود');
    }

    final create = await http.post(
      Uri.parse('$_apiBase/user/repos'),
      headers: _headers(token),
      body: jsonEncode({
        'name': repoName,
        'description': description,
        'private': false,
        'auto_init': true,
      }),
    );
    if (create.statusCode == 422) {
      throw Exception('اسم المشروع مستخدم مسبقاً أو غير صالح');
    }
    if (create.statusCode != 201) {
      throw Exception('فشل إنشاء المستودع (${create.statusCode})');
    }
    final data = jsonDecode(create.body) as Map<String, dynamic>;
    return (data['default_branch'] as String?) ?? 'main';
  }

  static Future<void> uploadFilesBatch(
    String token,
    String owner,
    String repo,
    String branch,
    Map<String, List<int>> files, {
    String message = 'Deploy via ZipSite',
  }) async {
    // 1. Get latest commit ref (retry briefly after auto_init)
    String? baseCommitSha;
    String? baseTreeSha;
    for (var i = 0; i < 4; i++) {
      final refRes = await http.get(
        Uri.parse('$_apiBase/repos/$owner/$repo/git/ref/heads/$branch'),
        headers: _headers(token),
      );
      if (refRes.statusCode == 200) {
        final refData = jsonDecode(refRes.body) as Map<String, dynamic>;
        baseCommitSha = (refData['object'] as Map<String, dynamic>)['sha'] as String;
        final commitRes = await http.get(
          Uri.parse('$_apiBase/repos/$owner/$repo/git/commits/$baseCommitSha'),
          headers: _headers(token),
        );
        if (commitRes.statusCode == 200) {
          final cData = jsonDecode(commitRes.body) as Map<String, dynamic>;
          baseTreeSha = (cData['tree'] as Map<String, dynamic>)['sha'] as String;
        }
        break;
      }
      await Future.delayed(const Duration(seconds: 2));
    }

    if (baseCommitSha == null || baseTreeSha == null) {
      // Create initial README to initialize repo
      await http.put(
        Uri.parse('$_apiBase/repos/$owner/$repo/contents/README.md'),
        headers: _headers(token),
        body: jsonEncode({
          'message': 'Initialize repository',
          'content': base64Encode(utf8.encode('# $repo\nDeployed with ZipSite')),
          'branch': branch,
        }),
      );
      final refRes = await http.get(
        Uri.parse('$_apiBase/repos/$owner/$repo/git/ref/heads/$branch'),
        headers: _headers(token),
      );
      final refData = jsonDecode(refRes.body) as Map<String, dynamic>;
      baseCommitSha = (refData['object'] as Map<String, dynamic>)['sha'] as String;
      final commitRes = await http.get(
        Uri.parse('$_apiBase/repos/$owner/$repo/git/commits/$baseCommitSha'),
        headers: _headers(token),
      );
      final cData = jsonDecode(commitRes.body) as Map<String, dynamic>;
      baseTreeSha = (cData['tree'] as Map<String, dynamic>)['sha'] as String;
    }

    // 2. Create blobs
    final treeItems = <Map<String, dynamic>>[];
    for (final entry in files.entries) {
      final path = entry.key;
      final blobRes = await http.post(
        Uri.parse('$_apiBase/repos/$owner/$repo/git/blobs'),
        headers: _headers(token),
        body: jsonEncode({
          'content': base64Encode(entry.value),
          'encoding': 'base64',
        }),
      );
      if (blobRes.statusCode != 201) {
        throw Exception('فشل رفع الملف: $path (${blobRes.statusCode})');
      }
      final blobData = jsonDecode(blobRes.body) as Map<String, dynamic>;
      treeItems.add({
        'path': path,
        'mode': '100644',
        'type': 'blob',
        'sha': blobData['sha'],
      });
    }

    // 3. Create tree
    final treeRes = await http.post(
      Uri.parse('$_apiBase/repos/$owner/$repo/git/trees'),
      headers: _headers(token),
      body: jsonEncode({
        'base_tree': baseTreeSha,
        'tree': treeItems,
      }),
    );
    if (treeRes.statusCode != 201) {
      throw Exception('فشل إنشاء بنية الملفات (${treeRes.statusCode})');
    }
    final newTreeSha = (jsonDecode(treeRes.body) as Map<String, dynamic>)['sha'] as String;

    // 4. Create commit
    final newCommitRes = await http.post(
      Uri.parse('$_apiBase/repos/$owner/$repo/git/commits'),
      headers: _headers(token),
      body: jsonEncode({
        'message': message,
        'tree': newTreeSha,
        'parents': [baseCommitSha],
      }),
    );
    if (newCommitRes.statusCode != 201) {
      throw Exception('فشل حفظ التغييرات (${newCommitRes.statusCode})');
    }
    final newCommitSha = (jsonDecode(newCommitRes.body) as Map<String, dynamic>)['sha'] as String;

    // 5. Update branch ref
    final patchRes = await http.patch(
      Uri.parse('$_apiBase/repos/$owner/$repo/git/refs/heads/$branch'),
      headers: _headers(token),
      body: jsonEncode({'sha': newCommitSha, 'force': true}),
    );
    if (patchRes.statusCode != 200) {
      throw Exception('فشل تحديث الفرع (${patchRes.statusCode})');
    }
  }

  static Future<String> enableGitHubPages(
    String token,
    String owner,
    String repo,
    String branch, {
    required bool useWorkflow,
  }) async {
    final body = useWorkflow
        ? {'build_type': 'workflow'}
        : {
            'build_type': 'legacy',
            'source': {'branch': branch, 'path': '/'},
          };
    final res = await http.post(
      Uri.parse('$_apiBase/repos/$owner/$repo/pages'),
      headers: _headers(token),
      body: jsonEncode(body),
    );
    if (res.statusCode == 201) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['html_url'] as String?) ?? 'https://$owner.github.io/$repo/';
    }
    if (res.statusCode == 409) {
      return 'https://$owner.github.io/$repo/';
    }
    // Try PUT if pages already existed with different build_type
    final putRes = await http.put(
      Uri.parse('$_apiBase/repos/$owner/$repo/pages'),
      headers: _headers(token),
      body: jsonEncode(body),
    );
    if (putRes.statusCode == 204 || putRes.statusCode == 200) {
      return 'https://$owner.github.io/$repo/';
    }
    return 'https://$owner.github.io/$repo/';
  }

  static Future<void> deleteRepo(String token, String owner, String repo) async {
    final res = await http.delete(
      Uri.parse('$_apiBase/repos/$owner/$repo'),
      headers: _headers(token),
    );
    if (res.statusCode != 204) {
      throw Exception('فشل حذف المستودع (${res.statusCode}). تأكد من منح صلاحية delete_repo للرمز.');
    }
  }

  static String viteDeployWorkflow(String branch) => '''name: Deploy to GitHub Pages

on:
  push:
    branches: [ "$branch" ]
  workflow_dispatch:

permissions:
  contents: read
  pages: write
  id-token: write

jobs:
  build_and_deploy:
    environment:
      name: github-pages
      url: \${{ steps.deployment.outputs.page_url }}
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20
      - run: npm install
      - run: npm run build
      - uses: actions/configure-pages@v5
      - uses: actions/upload-pages-artifact@v3
        with:
          path: dist
      - id: deployment
        uses: actions/deploy-pages@v4
''';
}
