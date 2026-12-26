import 'dart:convert';
import 'package:flutter/material.dart';
import '../config.dart';
import '../l10n.dart';
import '../models/project_models.dart';
import '../services/github_service.dart';
import '../services/storage_service.dart';
import 'success_screen.dart';

class DeployScreen extends StatefulWidget {
  final String token;
  final String owner;
  final String repoName;
  final DetectedProject project;
  final bool isUpdate;
  final bool cloudBackendOnly;
  final bool isAr;

  const DeployScreen({
    super.key,
    required this.token,
    required this.owner,
    required this.repoName,
    required this.project,
    required this.isUpdate,
    required this.cloudBackendOnly,
    required this.isAr,
  });

  @override
  State<DeployScreen> createState() => _DeployScreenState();
}

class _DeployScreenState extends State<DeployScreen> {
  late List<DeployStep> _steps;
  double _progress = 0.05;
  String? _error;

  L10n get l => L10n(widget.isAr);

  @override
  void initState() {
    super.initState();
    _initSteps();
    _runDeployment();
  }

  void _initSteps() {
    _steps = [
      DeployStep(
        titleAr: widget.isUpdate ? 'التحقق من المستودع' : 'إنشاء مستودع على GitHub',
        titleEn: widget.isUpdate ? 'Check repository' : 'Create GitHub repository',
      ),
      DeployStep(
        titleAr: 'رفع ملفات المشروع',
        titleEn: 'Upload project files',
      ),
      DeployStep(
        titleAr: widget.cloudBackendOnly
            ? 'تجهيز المستودع للاستضافة السحابية'
            : 'تفعيل GitHub Pages',
        titleEn: widget.cloudBackendOnly
            ? 'Prepare repository for cloud backend'
            : 'Enable GitHub Pages',
      ),
      DeployStep(
        titleAr: 'توليد الرابط النهائي',
        titleEn: 'Generate live URL',
      ),
    ];
  }

  Future<void> _runDeployment() async {
    setState(() {
      _error = null;
      _progress = 0.08;
      _initSteps();
    });

    try {
      // Step 1
      _setStep(0, StepStateType.running, 0.18);
      final branch = await GitHubService.ensureRepo(
        widget.token,
        widget.owner,
        widget.repoName,
        isUpdate: widget.isUpdate,
        description: widget.cloudBackendOnly
            ? 'Backend project uploaded with ZipSite'
            : 'Static site deployed with ZipSite',
      );
      _setStep(0, StepStateType.done, 0.35);

      // Step 2
      _setStep(1, StepStateType.running, 0.48);
      final filesToUpload = Map<String, List<int>>.from(widget.project.files);
      final useWorkflow =
          !widget.cloudBackendOnly && widget.project.hasViteOrReact;
      if (useWorkflow) {
        filesToUpload['.github/workflows/deploy.yml'] =
            utf8.encode(GitHubService.viteDeployWorkflow(branch));
      }
      await GitHubService.uploadFilesBatch(
        widget.token,
        widget.owner,
        widget.repoName,
        branch,
        filesToUpload,
        message: widget.isUpdate ? 'Update site via ZipSite' : 'Deploy via ZipSite',
      );
      await StorageService.addTrackedRepo(widget.repoName);
      _setStep(1, StepStateType.done, 0.72);

      // Step 3
      _setStep(2, StepStateType.running, 0.84);
      String finalUrl;
      if (widget.cloudBackendOnly) {
        finalUrl = 'https://github.com/${widget.owner}/${widget.repoName}';
      } else {
        finalUrl = await GitHubService.enableGitHubPages(
          widget.token,
          widget.owner,
          widget.repoName,
          branch,
          useWorkflow: useWorkflow,
        );
      }
      _setStep(2, StepStateType.done, 0.94);

      // Step 4
      _setStep(3, StepStateType.running, 0.98);
      await Future.delayed(const Duration(milliseconds: 500));
      _setStep(3, StepStateType.done, 1.0);

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => SuccessScreen(
            url: finalUrl,
            repoName: widget.repoName,
            isBackendRepo: widget.cloudBackendOnly,
            isAr: widget.isAr,
          ),
        ),
      );
    } catch (e) {
      final idx = _steps.indexWhere((s) => s.state == StepStateType.running);
      if (idx != -1) _steps[idx].state = StepStateType.error;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _setStep(int index, StepStateType state, double progress) {
    if (!mounted) return;
    setState(() {
      _steps[index].state = state;
      _progress = progress;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pct = (_progress * 100).round();
    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Text(
          l.t('جارٍ نشر ${widget.repoName}', 'Deploying ${widget.repoName}'),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 17),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 12),
            SizedBox(
              width: 140,
              height: 140,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CircularProgressIndicator(
                      value: _progress,
                      strokeWidth: 10,
                      color: _error != null ? AppColors.danger : AppColors.accent,
                      backgroundColor: AppColors.surface,
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Expanded(
              child: ListView.separated(
                itemCount: _steps.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final s = _steps[i];
                  Color border = AppColors.border;
                  Widget icon;
                  switch (s.state) {
                    case StepStateType.done:
                      border = AppColors.success;
                      icon = const Icon(Icons.check_circle, color: AppColors.success);
                      break;
                    case StepStateType.running:
                      border = AppColors.accent;
                      icon = const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.accent,
                        ),
                      );
                      break;
                    case StepStateType.error:
                      border = AppColors.danger;
                      icon = const Icon(Icons.error, color: AppColors.danger);
                      break;
                    case StepStateType.pending:
                      icon = const Icon(Icons.radio_button_unchecked,
                          color: AppColors.textMuted);
                  }
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        icon,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            widget.isAr ? s.titleAr : s.titleEn,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (_error != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Color.fromRGBO(239, 68, 68, 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.danger),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _runDeployment,
                  child: Text(
                    l.t('إعادة المحاولة', 'Retry'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
