import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../data/templates.dart';
import '../l10n.dart';
import '../models/project_models.dart';
import '../services/github_service.dart';
import '../services/storage_service.dart';
import '../services/zip_analyzer.dart';
import 'deploy_screen.dart';

class HomeShell extends StatefulWidget {
  final String token;
  final GitHubUser user;
  final bool isAr;
  final VoidCallback onToggleLang;
  final Future<void> Function() onLogout;

  const HomeShell({
    super.key,
    required this.token,
    required this.user,
    required this.isAr,
    required this.onToggleLang,
    required this.onLogout,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  // Upload state
  DetectedProject? _selectedProject;
  String? _selectedFileName;
  final TextEditingController _nameController = TextEditingController();
  bool _cloudBackendMode = false;
  bool _analyzing = false;

  // Sites state
  List<DeployedSite> _sites = [];
  bool _loadingSites = false;
  String? _sitesError;

  L10n get l => L10n(widget.isAr);

  @override
  void initState() {
    super.initState();
    _loadSites();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadSites() async {
    setState(() {
      _loadingSites = true;
      _sitesError = null;
    });
    try {
      final tracked = await StorageService.getTrackedRepos();
      final list = await GitHubService.listSites(
        widget.token,
        widget.user.login,
        tracked,
      );
      if (!mounted) return;
      setState(() {
        _sites = list;
        _loadingSites = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sitesError = e.toString().replaceFirst('Exception: ', '');
        _loadingSites = false;
      });
    }
  }

  Future<void> _pickZip({String? updateRepoName}) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null) {
        _snack(l.t('تعذّر قراءة بيانات الملف', 'Could not read file bytes'), error: true);
        return;
      }
      setState(() => _analyzing = true);
      final project = ZipAnalyzer.analyzeZipBytes(file.bytes!, file.name);
      setState(() => _analyzing = false);

      if (updateRepoName != null) {
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DeployScreen(
              token: widget.token,
              owner: widget.user.login,
              repoName: updateRepoName,
              project: project,
              isUpdate: true,
              cloudBackendOnly: !project.isStatic,
              isAr: widget.isAr,
            ),
          ),
        );
        _loadSites();
        return;
      }

      setState(() {
        _selectedProject = project;
        _selectedFileName = file.name;
        _nameController.text = project.suggestedName;
        _cloudBackendMode = !project.isStatic;
      });
    } catch (e) {
      setState(() => _analyzing = false);
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _deploySelected() async {
    final project = _selectedProject;
    if (project == null) {
      _snack(l.t('اختر ملف ZIP أولاً', 'Select a ZIP file first'), error: true);
      return;
    }
    final repoName = ZipAnalyzer.sanitizeRepoName(_nameController.text);
    _nameController.text = repoName;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeployScreen(
          token: widget.token,
          owner: widget.user.login,
          repoName: repoName,
          project: project,
          isUpdate: false,
          cloudBackendOnly: _cloudBackendMode,
          isAr: widget.isAr,
        ),
      ),
    );
    _loadSites();
  }

  Future<void> _deployTemplate(SiteTemplate tpl) async {
    final proj = ZipAnalyzer.fromTemplate(tpl);
    final controller = TextEditingController(text: proj.suggestedName);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          widget.isAr ? tpl.titleAr : tpl.titleEn,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            labelText: l.t('اسم المشروع', 'Project name'),
            labelStyle: const TextStyle(color: AppColors.textMuted),
            filled: true,
            fillColor: AppColors.bgDeep,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.t('إلغاء', 'Cancel'),
                style: const TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.t('نشر القالب', 'Deploy'),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final repoName = ZipAnalyzer.sanitizeRepoName(controller.text);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeployScreen(
          token: widget.token,
          owner: widget.user.login,
          repoName: repoName,
          project: proj,
          isUpdate: false,
          cloudBackendOnly: false,
          isAr: widget.isAr,
        ),
      ),
    );
    _loadSites();
  }

  Future<void> _confirmDelete(DeployedSite site) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          l.t('حذف المشروع؟', 'Delete site?'),
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          l.t(
            'سيتم حذف المستودع ${site.repoName} نهائياً من حساب GitHub.',
            'Repository ${site.repoName} will be permanently deleted from GitHub.',
          ),
          style: const TextStyle(color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.t('إلغاء', 'Cancel'),
                style: const TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.t('حذف', 'Delete'),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await GitHubService.deleteRepo(widget.token, site.owner, site.repoName);
      await StorageService.removeTrackedRepo(site.repoName);
      _snack(l.t('تم حذف المشروع', 'Site deleted'));
      _loadSites();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error ? AppColors.danger : AppColors.surface,
        content: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildDeployTab(),
      _buildSitesTab(),
      _buildTemplatesTab(),
      _buildSettingsTab(),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      appBar: AppBar(
        backgroundColor: AppColors.bgDeep,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.accent],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.folder_zip_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Text(
              'ZipSite',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                '@${widget.user.login}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        onTap: (i) {
          setState(() => _tab = i);
          if (i == 1) _loadSites();
        },
        backgroundColor: AppColors.bg,
        selectedItemColor: AppColors.accent,
        unselectedItemColor: AppColors.textMuted,
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.rocket_launch_rounded),
            label: l.t('نشر جديد', 'Deploy'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.language_rounded),
            label: l.t('مواقعي', 'My Sites'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.dashboard_customize_rounded),
            label: l.t('القوالب', 'Templates'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.settings_rounded),
            label: l.t('الإعدادات', 'Settings'),
          ),
        ],
      ),
    );
  }

  Widget _buildDeployTab() {
    final proj = _selectedProject;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.t('نشر مشروع جديد', 'New Deployment'),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l.t(
              'ارفع ملف ZIP لموقعك وسيتم اكتشاف النوع وتجهيز الرابط تلقائياً.',
              'Upload your website ZIP and we will detect and deploy it.',
            ),
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 20),
          InkWell(
            onTap: _analyzing ? null : () => _pickZip(),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: proj != null ? AppColors.success : AppColors.accent,
                  width: 1.5,
                ),
              ),
              child: _analyzing
                  ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
                  : Column(
                      children: [
                        Icon(
                          proj != null
                              ? Icons.check_circle_rounded
                              : Icons.cloud_upload_rounded,
                          size: 48,
                          color: proj != null ? AppColors.success : AppColors.accent,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          proj != null
                              ? (_selectedFileName ?? 'project.zip')
                              : l.t('اضغط لاختيار ملف ZIP', 'Tap to select ZIP file'),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          proj != null
                              ? '${proj.files.length} ${l.t("ملفات", "files")} • ${proj.formattedSize}'
                              : l.t('يدعم HTML/CSS/JS, Vite, React, PHP, Python',
                                  'Supports HTML/CSS/JS, Vite, React, PHP, Python'),
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
            ),
          ),
          if (proj != null) ...[
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _pill(
                  proj.isStatic
                      ? l.t('موقع ثابت (Static)', 'Static Site')
                      : l.t('مشروع سيرفر (Backend)', 'Backend Project'),
                  proj.isStatic ? AppColors.success : AppColors.warning,
                ),
                _pill(proj.language, AppColors.accent),
                if (proj.hasProjectJson) _pill('project.json', AppColors.primary),
                if (proj.needsDb) _pill('Database', AppColors.warning),
              ],
            ),
            if (!proj.isStatic) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Color.fromRGBO(245, 158, 11, 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.warning),
                ),
                child: Text(
                  l.t(
                    'GitHub Pages لا يشغّل PHP/Python/قواعد البيانات مباشرة. سيتم رفع السورس إلى GitHub لربطه باستضافة سحابية مثل Render أو Railway.',
                    'GitHub Pages cannot run PHP/Python/DB directly. Source will be pushed to GitHub ready for Render/Railway.',
                  ),
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              l.t('اسم الموقع / المستودع', 'Site / Repository Name'),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'my-awesome-site',
                hintStyle: const TextStyle(color: AppColors.textMuted),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _modeChip(
                    title: 'GitHub Pages',
                    selected: !_cloudBackendMode,
                    onTap: () => setState(() => _cloudBackendMode = false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _modeChip(
                    title: l.t('رفع للاستضافة السحابية', 'Cloud Repo Only'),
                    selected: _cloudBackendMode,
                    onTap: () => setState(() => _cloudBackendMode = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _deploySelected,
              icon: const Icon(Icons.rocket_launch_rounded, color: Colors.white),
              label: Text(
                _cloudBackendMode
                    ? l.t('رفع المشروع إلى GitHub', 'Upload to GitHub')
                    : l.t('نشر الموقع الآن', 'Deploy Live'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSitesTab() {
    if (_loadingSites) {
      return const Center(child: CircularProgressIndicator(color: AppColors.accent));
    }
    if (_sitesError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, color: AppColors.danger, size: 48),
              const SizedBox(height: 12),
              Text(_sitesError!, style: const TextStyle(color: AppColors.textPrimary)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadSites,
                child: Text(l.t('إعادة المحاولة', 'Retry')),
              ),
            ],
          ),
        ),
      );
    }
    if (_sites.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadSites,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            const Icon(Icons.web_asset_off_rounded, color: AppColors.textMuted, size: 56),
            const SizedBox(height: 12),
            Center(
              child: Text(
                l.t('لا توجد مواقع منشورة بعد', 'No deployed sites yet'),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 15),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadSites,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _sites.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final site = _sites[i];
          final url = site.hasPages ? site.effectiveUrl : site.htmlUrl;
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: site.hasPages ? AppColors.success : AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        site.repoName,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      site.hasPages ? 'Live' : 'Repo',
                      style: TextStyle(
                        color: site.hasPages ? AppColors.success : AppColors.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  url,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: l.t('فتح', 'Open'),
                      icon: const Icon(Icons.open_in_new, color: AppColors.accent),
                      onPressed: () => launchUrl(
                        Uri.parse(url),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    IconButton(
                      tooltip: l.t('نسخ الرابط', 'Copy'),
                      icon: const Icon(Icons.copy_rounded, color: AppColors.textPrimary),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: url));
                        _snack(l.t('تم نسخ الرابط', 'Link copied'));
                      },
                    ),
                    IconButton(
                      tooltip: l.t('تحديث ZIP', 'Update ZIP'),
                      icon: const Icon(Icons.sync_rounded, color: AppColors.primary),
                      onPressed: () => _pickZip(updateRepoName: site.repoName),
                    ),
                    IconButton(
                      tooltip: l.t('حذف', 'Delete'),
                      icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                      onPressed: () => _confirmDelete(site),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTemplatesTab() {
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: builtInTemplates.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, i) {
        final tpl = builtInTemplates[i];
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.isAr ? tpl.titleAr : tpl.titleEn,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _pill(tpl.tag, AppColors.accent),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                widget.isAr ? tpl.descAr : tpl.descEn,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _deployTemplate(tpl),
                  icon: const Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 18),
                  label: Text(
                    l.t('نشر هذا القالب الآن', 'Deploy Template'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primary,
                backgroundImage: widget.user.avatarUrl != null
                    ? NetworkImage(widget.user.avatarUrl!)
                    : null,
                child: widget.user.avatarUrl == null
                    ? const Icon(Icons.person, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.user.name ?? widget.user.login,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '@${widget.user.login}',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _settingsTile(
          icon: Icons.language,
          title: l.t('اللغة', 'Language'),
          trailing: Text(
            widget.isAr ? 'العربية' : 'English',
            style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold),
          ),
          onTap: widget.onToggleLang,
        ),
        const SizedBox(height: 12),
        _settingsTile(
          icon: Icons.vpn_key_outlined,
          title: 'GitHub OAuth Client ID',
          trailing: Text(
            AppConfig.githubClientId.isEmpty
                ? l.t('غير مضبوط', 'Not set')
                : l.t('مضبوط', 'Configured'),
            style: TextStyle(
              color: AppConfig.githubClientId.isEmpty
                  ? AppColors.warning
                  : AppColors.success,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          onTap: () {},
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.danger),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: widget.onLogout,
          icon: const Icon(Icons.logout_rounded, color: AppColors.danger),
          label: Text(
            l.t('تسجيل الخروج', 'Log Out'),
            style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _settingsTile({
    required IconData icon,
    required String title,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Color.fromRGBO(color.red, color.green, color.blue, 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _modeChip({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.border,
          ),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
