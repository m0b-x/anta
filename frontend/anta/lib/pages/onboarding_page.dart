import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import '../constants/public_holidays.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/database_import_dialog.dart';
import '../services/backup_service.dart';
import '../services/database_manager.dart';
import '../services/public_holiday_service.dart';
import '../services/settings_service.dart';
import '../utils/custom_snackbar.dart';

class OnboardingPage extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingPage({super.key, required this.onComplete});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  bool _isImporting = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    const padding = EdgeInsets.all(24.0);

    return Scaffold(
      body: SafeArea(
        // Centred while it fits; at German 200 % on a small phone the column
        // is taller than the screen and Restore from backup sat below it
        // (S3), so the page scrolls then. The minimum height keeps the
        // spacers' centring, which a scroll view alone would collapse.
        child: LayoutBuilder(
          builder: (context, constraints) => Semantics(
            identifier: SemanticsIds.onboardingList,
            child: SingleChildScrollView(
              padding: padding,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - padding.vertical).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(),
                      Icon(
                        Icons.auto_stories,
                        size: 80,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        l10n.welcomeToApp,
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.onboardingDescription,
                        style: textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const Spacer(),
                      if (_isImporting)
                        const CircularProgressIndicator()
                      else ...[
                        AutomationId(
                          identifier: SemanticsIds.onboardingStartFresh,
                          child: FilledButton.icon(
                            onPressed: _startFresh,
                            icon: const Icon(Icons.add),
                            label: Text(l10n.startFresh),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(double.infinity, 56),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        AutomationId(
                          identifier: SemanticsIds.onboardingRestore,
                          child: OutlinedButton.icon(
                            onPressed: _importBackup,
                            icon: const Icon(Icons.restore),
                            label: Text(l10n.restoreFromBackup),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 56),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Text(
                        l10n.onboardingHowToHint,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _startFresh() async {
    final languageCode = Localizations.localeOf(context).languageCode;
    final settings = await SettingsService.getInstance();
    await settings.setOnboardingCompleted(true);
    // A new workspace starts on the holiday set of the language it opened
    // in; a failure here must never keep the user on the welcome screen.
    try {
      final holidays = await PublicHolidayService.getInstance();
      await holidays.setProfile(
        PublicHolidays.profileForLanguage(languageCode),
        reconcile: false,
      );
    } catch (e) {
      debugPrint('[Onboarding] holiday profile not set: $e');
    }
    if (!mounted) return;
    widget.onComplete();
  }

  Future<void> _importBackup() async {
    final l10n = AppLocalizations.of(context)!;

    try {
      final result = await FilePicker.pickFile(type: FileType.any);

      if (result == null) return;
      final path = result.path;
      if (path == null || !mounted) return;

      setState(() => _isImporting = true);

      final dbManager = await DatabaseManager.getInstance();

      // A .db restore swaps the active database, which requires a restart.
      if (await dbManager.isSqliteFile(path)) {
        await _restoreFromDatabaseFile(dbManager, path);
        return;
      }

      final backup = await BackupService.readBackupFile(path);

      final backupService = await BackupService.getInstance();
      final validation = await backupService.validateBackupData(backup);

      // Every return below leaves `_isImporting` to the `finally`, which
      // checks `mounted`.
      if (!validation.isValid) {
        debugPrint('[Onboarding] invalid backup: ${validation.error}');
        if (mounted) {
          CustomSnackbar.showError(context, l10n.invalidBackupFile);
        }
        return;
      }

      // A page closed while the file was read cannot ask, and a restore
      // nobody confirmed must not run.
      if (!mounted) return;
      final shouldImport = await _showImportConfirmation(validation);
      if (shouldImport != true) return;

      final importResult = await backupService.importFromData(
        backup as Map<String, dynamic>,
      );

      if (mounted) {
        if (importResult.success) {
          final imported = l10n.importSuccess(
            importResult.foldersImported,
            importResult.notesImported,
          );
          // What the restore left out is said, never only logged.
          final skipped = importResult.skipped;
          CustomSnackbar.showSuccess(
            context,
            skipped > 0
                ? '$imported\n${l10n.importSkipped(skipped)}'
                : imported,
          );

          final settings = await SettingsService.getInstance();
          await settings.setOnboardingCompleted(true);
          widget.onComplete();
        } else {
          debugPrint('[Onboarding] import failed: ${importResult.error}');
          CustomSnackbar.showError(context, l10n.importFailed);
        }
      }
    } catch (e, st) {
      debugPrint('[Onboarding] import failed: $e\n$st');
      if (mounted) {
        CustomSnackbar.showError(context, l10n.importFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  Future<void> _restoreFromDatabaseFile(
    DatabaseManager dbManager,
    String sourcePath,
  ) async {
    final l10n = AppLocalizations.of(context)!;

    try {
      final name = await dbManager.suggestDatabaseName(
        p.basenameWithoutExtension(sourcePath),
      );
      if (!mounted) return;
      final imported = await DatabaseImportDialog.run(
        context,
        (progress) =>
            dbManager.importDatabase(sourcePath, name, progress: progress),
      );
      if (!imported) return;
      await dbManager.setActiveDatabaseName(name);

      final settings = await SettingsService.getInstance();
      await settings.setOnboardingCompleted(true);

      if (!mounted) return;
      await AppDialogs.action(
        context,
        title: l10n.restartRequiredTitle,
        content: l10n.restartRequiredNewDatabase,
        actionText: l10n.exitApp,
        icon: Icons.restart_alt_rounded,
        onAction: () => SystemNavigator.pop(),
      );
    } catch (e, st) {
      debugPrint('[Onboarding] restore from file failed: $e\n$st');
      if (mounted) {
        CustomSnackbar.showError(context, l10n.importFailed);
      }
    }
  }

  Future<bool> _showImportConfirmation(BackupValidationResult validation) {
    final l10n = AppLocalizations.of(context)!;

    return AppDialogs.confirm(
      context,
      title: l10n.confirmImport,
      confirmText: l10n.import,
      // Into an install that holds nothing yet: the one confirm that has
      // nothing to lose.
      enterConfirms: true,
      contentWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.backupContains),
          const SizedBox(height: 8),
          Text('• ${l10n.onboardingBackupFolders(validation.folderCount)}'),
          Text('• ${l10n.onboardingBackupNotes(validation.noteCount)}'),
          if (validation.exportedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              l10n.exportedOn(validation.exportedAt!),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
