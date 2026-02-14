import 'dart:async';
import 'dart:io'; // Required for Directory and Platform checks
import 'dart:ui'; // Required for ImageFilter
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_app_installer/flutter_app_installer.dart';
import 'package:quran_media/UI/widgets/glassyContainer.dart';
import 'package:quran_media/service/AppState.dart'; // Ensure correct path
import 'package:quran_media/service/services.dart'; // Ensure correct path and functions exist
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart'; // For downloading updates
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
//import 'package:open_file_plus/open_file_plus.dart'; // To open the downloaded APK
import 'chat.dart'; // Ensure correct path

class MySettings extends StatefulWidget {
  const MySettings({
    super.key,
    required this.versionOLD,
    required this.versionNew,
    required this.LinkNew,
    required this.whatnew,
  });
  final String versionOLD;
  final String versionNew;
  final String LinkNew;
  final String whatnew;

  @override
  State<MySettings> createState() => _MySettingsState();
}

class _MySettingsState extends State<MySettings> {
  // Use ValueNotifier for reactive permission status updates
  final ValueNotifier<PermissionStatus> _storageStatus = ValueNotifier(
    PermissionStatus.denied,
  );
  final ValueNotifier<PermissionStatus> _microphoneStatus = ValueNotifier(
    PermissionStatus.denied,
  );
  final ValueNotifier<PermissionStatus> _notificationStatus = ValueNotifier(
    PermissionStatus.denied,
  );

  String _appStoragePath = "..."; // For export path display

  // Define permissions (Adjust storage permission based on actual need)
  // Using manageExternalStorage requires special justification on Play Store.
  // Consider Permission.storage for broader compatibility or media-specific ones if applicable.
  final Permission _storagePermission = Platform.isAndroid
      ? Permission.manageExternalStorage
      : Permission.photos;
  final Permission _microphonePermission = Permission.microphone;
  final Permission _notificationPermission = Permission.notification;

  @override
  void initState() {
    super.initState();
    _checkInitialPermissions();
    _loadAppStoragePath();
  }

  Future<void> _checkInitialPermissions() async {
    // Check all permissions concurrently
    final statuses = await Future.wait([
      _storagePermission.status,
      _microphonePermission.status,
      _notificationPermission.status,
    ]);
    if (mounted) {
      _storageStatus.value = statuses[0];
      _microphoneStatus.value = statuses[1];
      _notificationStatus.value = statuses[2];
    }
  }

  Future<void> _loadAppStoragePath() async {
    try {
      _appStoragePath =
          await getAppStoragePath(); // Assuming this function exists
      if (mounted) setState(() {});
    } catch (e) {
      print("Error getting app storage path: $e");
      if (mounted) setState(() => _appStoragePath = "خطأ في تحميل المسار");
    }
  }

  // Unified permission request function
  Future<void> _requestOrOpenSettings(
    Permission permission,
    ValueNotifier<PermissionStatus> statusNotifier,
  ) async {
    final currentStatus = await permission.status;
    if (currentStatus.isPermanentlyDenied) {
      _showOpenSettingsDialog(
        "الإذن مرفوض بشكل دائم",
        "يرجى الذهاب إلى إعدادات التطبيق لمنح الإذن يدويًا.",
      );
    } else if (!currentStatus.isGranted) {
      final newStatus = await permission.request();
      if (mounted) statusNotifier.value = newStatus;
      if (newStatus.isPermanentlyDenied) {
        _showOpenSettingsDialog(
          "الإذن مرفوض بشكل دائم",
          "يرجى الذهاب إلى إعدادات التطبيق لمنح الإذن يدويًا.",
        );
      }
    }
    // If already granted, do nothing on tap
  }

  void _showOpenSettingsDialog(String title, String content) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("حسنًا"),
          ),
          TextButton(
            onPressed: () {
              openAppSettings(); // Opens app settings
              Navigator.pop(context);
            },
            child: const Text("فتح الإعدادات"),
          ),
        ],
      ),
    );
  }

  // --- Dialog Functions ---

  void _showDeleteDialog(BuildContext context) {
    bool deleteCache = false;
    bool deleteExported = false;

    showDialog(
      context: context,
      // Use a transparent barrier for a more modern feel with blur
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (dialogContext) {
        return BackdropFilter(
          // Apply blur to the background
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: StatefulBuilder(
            builder: (context, setStateDialog) {
              return AlertDialog(
                // Modern styling for AlertDialog
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surface.withOpacity(0.85), // Slightly transparent
                elevation: 0, // Remove default shadow, rely on blur/border
                title: const Text(
                  "تنظيف التخزين",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildDeleteCheckbox(
                      context: context,
                      title: "ملفات الكاش والتعديل",
                      subtitle: "الصوتيات والصور المؤقتة",
                      value: deleteCache,
                      onChanged: (val) =>
                          setStateDialog(() => deleteCache = val!),
                    ),
                    const Divider(height: 1, thickness: 0.5),
                    _buildDeleteCheckbox(
                      context: context,
                      title: "الفيديوهات النهائية المحفوظة",
                      subtitle: "في مسار الحفظ: $_appStoragePath",
                      value: deleteExported,
                      onChanged: (val) =>
                          setStateDialog(() => deleteExported = val!),
                    ),
                  ],
                ),
                actionsPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text("إلغاء"),
                  ),
                  // Use FilledButton.tonal for a softer primary action look
                  FilledButton.tonalIcon(
                    icon: const Icon(CupertinoIcons.delete, size: 18),
                    label: const Text("تأكيد الحذف"),
                    onPressed: (!deleteCache && !deleteExported)
                        ? null
                        : () async {
                            Navigator.pop(dialogContext);
                            // ... (rest of the delete logic remains the same) ...
                            final scaffoldMessenger = ScaffoldMessenger.of(
                              this.context,
                            );
                            int deletedCount = 0;
                            if (deleteCache) {
                              final tempDir = await getAppStoragePath();
                              if (await _deleteDirectoryContent(
                                tempDir,
                                scaffoldMessenger,
                              ))
                                deletedCount++;
                              await createAppFolders();
                            }
                            if (deleteExported) {
                              if (await _deleteDirectoryContent(
                                _appStoragePath,
                                scaffoldMessenger,
                              ))
                                deletedCount++;
                              await createAppFolders();
                            }
                            if (deletedCount > 0) {
                              scaffoldMessenger.showSnackBar(
                                const SnackBar(
                                  content: Text("تم حذف الملفات المحددة."),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              await createAppFolders();
                            }
                          },
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  // Helper for Checkbox styling
  Widget _buildDeleteCheckbox({
    required BuildContext context,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return CheckboxListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
      ),
      value: value,
      onChanged: onChanged,
      activeColor: Theme.of(context).colorScheme.primary,
      controlAffinity:
          ListTileControlAffinity.leading, // Checkbox on the right (due to RTL)
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8.0),
    );
  }

  Future<bool> _deleteDirectoryContent(
    String path,
    ScaffoldMessengerState scaffoldMessenger,
  ) async {
    // ... (delete logic remains the same as previous response) ...
    final directory = Directory(path);
    try {
      if (await directory.exists()) {
        print("Deleting content of: $path");
        await directory.list().forEach(
          (entity) async => await entity.delete(recursive: true),
        );
        return true;
      } else {
        print("Directory not found for deletion: $path");
        return false;
      }
    } catch (e) {
      print("Error deleting directory content $path: $e");
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text("خطأ أثناء حذف $path"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }
  }

  void _showUpdateDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (dialogContext) {
        // Use BackdropFilter here too for consistency
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: _UpdateDialogContent(
            // The stateful widget handles the rest
            versionNew: widget.versionNew,
            linkNew: widget.LinkNew,
            whatnew: widget.whatnew,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    var appState = Provider.of<AppState>(context);
    final theme = Theme.of(context);
    final bool hasUpdate = widget.versionOLD != widget.versionNew;

    return Scaffold(
      // Add Scaffold for background consistency if needed
      backgroundColor: theme.scaffoldBackgroundColor.withOpacity(
        0.95,
      ), // Slightly transparent bg
      body: ListView(
        padding: const EdgeInsets.symmetric(
          vertical: 15.0,
          horizontal: 10.0,
        ), // Overall padding
        children: [
          // --- Section: Update Banner ---
          if (hasUpdate)
            Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(28),
              color: theme.colorScheme.primaryContainer.withOpacity(
                0.6,
              )), // Highlight color with transparency
              child: GlassyContainer(
                // Use Glassy Card for the update banner
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  leading: Icon(
                    CupertinoIcons.gift_fill,
                    color: theme.colorScheme.onPrimaryContainer,
                    size: 28,
                  ),
                  title: Text(
                    "تحديث جديد متوفر (${widget.versionNew})",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  subtitle: Text(
                    "اضغط لعرض المميزات والتحديث",
                    style: TextStyle(
                      color: theme.colorScheme.onPrimaryContainer.withOpacity(
                        0.9,
                      ),
                    ),
                  ),
                  trailing: Icon(
                    CupertinoIcons.chevron_down,
                    color: theme.colorScheme.onPrimaryContainer,
                  ), // Chevron down indicates action
                  onTap: () => _showUpdateDialog(context),
                ),
              ),
            ),
          if (hasUpdate) const SizedBox(height: 15), // Spacing after banner
          // --- Section: General Settings ---
          _SettingsSectionTitle(title: "العام"),
          GlassyContainer(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 5,
                  ),
                  title: const Text("الوضع الداكن"),
                  value: appState.isDarkMode,
                  onChanged: (value) => appState.toggleTheme(),
                  secondary: Icon(
                    appState.isDarkMode
                        ? CupertinoIcons.moon_stars_fill
                        : CupertinoIcons.sun_max_fill,
                    color: theme.iconTheme.color,
                  ),
                  activeColor: theme.colorScheme.primary,
                ),
                const _DividerGlassy(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 5,
                  ),
                  leading: Icon(
                    CupertinoIcons.delete,
                    color: theme.iconTheme.color,
                  ),
                  title: const Text("تنظيف التخزين"),
                  subtitle: Text(
                    "حذف الكاش والفيديوهات المحفوظة",
                    style: TextStyle(fontSize: 12, color: theme.hintColor),
                  ),
                  trailing: Icon(
                    CupertinoIcons.chevron_forward,
                    color: theme.hintColor,
                    size: 20,
                  ),
                  onTap: () => _showDeleteDialog(context),
                ),
              ],
            ),
          ),

          // --- Section: Permissions ---
          _SettingsSectionTitle(title: "الأذونات"),
          GlassyContainer(
            child: Column(
              children: [
                _PermissionTileGlassy(
                  title: "الوصول للملفات/الوسائط",
                  statusNotifier: _storageStatus,
                  icon: CupertinoIcons.folder_fill,
                  onRequest: () => _requestOrOpenSettings(
                    _storagePermission,
                    _storageStatus,
                  ),
                ),
                const _DividerGlassy(),
                _PermissionTileGlassy(
                  title: "الوصول للميكروفون",
                  statusNotifier: _microphoneStatus,
                  icon: CupertinoIcons.mic_fill,
                  onRequest: () => _requestOrOpenSettings(
                    _microphonePermission,
                    _microphoneStatus,
                  ),
                ),
                const _DividerGlassy(),
                _PermissionTileGlassy(
                  title: "إرسال الإشعارات",
                  statusNotifier: _notificationStatus,
                  icon: CupertinoIcons.bell_fill,
                  onRequest: () => _requestOrOpenSettings(
                    _notificationPermission,
                    _notificationStatus,
                  ),
                ),
              ],
            ),
          ),

          // --- Section: Export Settings ---
          _SettingsSectionTitle(title: "الحفظ والمشاركة"),
          GlassyContainer(
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 5,
                  ),
                  leading: Icon(
                    CupertinoIcons.folder_fill_badge_plus,
                    color: theme.iconTheme.color,
                  ),
                  title: const Text("مسار حفظ الفيديوهات"),
                  subtitle: Text(
                    _appStoragePath,
                    style: TextStyle(fontSize: 12, color: theme.hintColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  // Optional onTap for changing path
                ),
                const _DividerGlassy(),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 5,
                  ),
                  secondary: Icon(
                    CupertinoIcons.app_badge_fill,
                    color: theme.iconTheme.color,
                  ),
                  title: const Text("إشعار عند اكتمال الحفظ"),
                  value: appState.showNotifitoEnd, // Assuming AppState has this
                  onChanged: (value) => appState.notifyEndChange(
                    value,
                  ), // Assuming AppState has this method
                  activeColor: theme.colorScheme.primary,
                  subtitle: Text(
                    "تنبيه عند انتهاء إنشاء الفيديو",
                    style: TextStyle(fontSize: 12, color: theme.hintColor),
                  ),
                ),
              ],
            ),
          ),

          // --- Section: Support & Development ---
          _SettingsSectionTitle(title: "الدعم والمساعدة"),
          GlassyContainer(
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 5,
                  ),
                  leading: Icon(
                    CupertinoIcons.chat_bubble_2_fill,
                    color: theme.iconTheme.color,
                  ),
                  title: const Text("الدعم الفني والاقتراحات"),
                  trailing: Icon(
                    CupertinoIcons.chevron_forward,
                    color: theme.hintColor,
                    size: 20,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (builder) => const ChatScreen()),
                  ),
                ),
                const _DividerGlassy(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 5,
                  ),
                  leading: Icon(
                    CupertinoIcons.person_crop_circle_fill,
                    color: theme.iconTheme.color,
                  ),
                  title: const Text("تواصل مع المطور"),
                  subtitle: Text(
                    " إنستقرام : w.uy4  "
                    ,
                    style: TextStyle(fontSize: 12, color: theme.hintColor),
                  ),
                  trailing: Icon(
                    CupertinoIcons.chevron_forward,
                    color: theme.hintColor,
                    size: 20,
                  ),
                  onTap: () async {
                    final username = "w.uy4";

                    final nativeUri = Uri.parse("instagram://user?username=$username");
                    final webUri = Uri.parse("https://www.instagram.com/$username");

                    try {
                      final launched = await launchUrl(nativeUri, mode: LaunchMode.externalApplication);

                      if (!launched) {
                        await launchUrl(webUri, mode: LaunchMode.externalApplication);
                      }
                    } catch (_) {
                      await launchUrl(webUri, mode: LaunchMode.externalApplication);
                    }
                  },
                ),
              ],
            ),
          ),

          // --- Section: App Version ---
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 30.0),
            child: Text(
              "إصدار التطبيق: ${widget.versionOLD}",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.hintColor.withOpacity(0.8),
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(height: 20), // Bottom padding
        ],
      ),
    );
  }
}

// Section Title (Slightly adjusted)
class _SettingsSectionTitle extends StatelessWidget {
  final String title;
  const _SettingsSectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        right: 16.0,
        left: 16.0,
        top: 15.0,
        bottom: 5.0,
      ),
      child: Text(
        title.toUpperCase(), // Uppercase for classic section feel
        style: TextStyle(
          fontSize: 12, // Smaller
          fontWeight: FontWeight.w600, // Bold
          color: Theme.of(context).colorScheme.primary.withOpacity(
            0.9,
          ), // Use primary color, slightly muted
          letterSpacing: 0.5, // Add spacing
        ),
      ),
    );
  }
}

// Glassy Divider
class _DividerGlassy extends StatelessWidget {
  const _DividerGlassy({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 0.8, // Thinner
      thickness: 0.8,
      indent: 16,
      endIndent: 16,
      color: Colors.white.withOpacity(0.15), // Match border color
    );
  }
}

// Permission Tile adapted for Glassy Card
class _PermissionTileGlassy extends StatelessWidget {
  final String title;
  final ValueNotifier<PermissionStatus> statusNotifier;
  final IconData icon;
  final VoidCallback onRequest;

  const _PermissionTileGlassy({
    required this.title,
    required this.statusNotifier,
    required this.icon,
    required this.onRequest,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<PermissionStatus>(
      valueListenable: statusNotifier,
      builder: (context, status, child) {
        Widget trailingWidget;
        String subtitleText;
        VoidCallback? onTapAction = onRequest;
        Color statusColor = theme.hintColor;

        switch (status) {
          case PermissionStatus.granted:
          case PermissionStatus.limited:
            trailingWidget = Icon(
              CupertinoIcons.check_mark_circled_solid,
              color: Colors.green.shade400,
              size: 22,
            );
            subtitleText = "الإذن ممنوح";
            statusColor = Colors.green.shade400;
            onTapAction = null; // Disable tap
            break;
          case PermissionStatus.denied:
            trailingWidget = Icon(
              CupertinoIcons.exclamationmark_circle_fill,
              color: theme.colorScheme.error,
              size: 22,
            );
            subtitleText = "اضغط لمنح الإذن";
            statusColor = theme.colorScheme.error;
            break;
          case PermissionStatus.permanentlyDenied:
          case PermissionStatus
              .restricted: // Group restricted with permanently denied for UI action
            trailingWidget = Icon(
              CupertinoIcons.gear_solid,
              color: Colors.orange.shade600,
              size: 22,
            );
            subtitleText = "الإذن مرفوض - افتح الإعدادات";
            statusColor = Colors.orange.shade600;
            onTapAction = () => openAppSettings(); // Always open settings
            break;
          default:
            trailingWidget = Icon(
              CupertinoIcons.question_circle_fill,
              color: theme.hintColor,
              size: 22,
            );
            subtitleText = "اضغط لطلب الإذن";
            break;
        }

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 5,
          ),
          leading: Icon(icon, color: statusColor), // Icon color reflects status
          title: Text(title),
          subtitle: Text(
            subtitleText,
            style: TextStyle(fontSize: 12, color: theme.hintColor),
          ),
          trailing: trailingWidget,
          onTap: onTapAction,
        );
      },
    );
  }
}

// Update Dialog (Keep the stateful logic, but wrap in styled AlertDialog)
class _UpdateDialogContent extends StatefulWidget {
  // ... (constructor remains the same) ...
  final String versionNew;
  final String linkNew;
  final String whatnew;

  const _UpdateDialogContent({
    required this.versionNew,
    required this.linkNew,
    required this.whatnew,
  });

  @override
  State<_UpdateDialogContent> createState() => _UpdateDialogContentState();
}

class _UpdateDialogContentState extends State<_UpdateDialogContent> {
  // ... (state variables _downloadProgress, _isProcessing, _downloadedFilePath remain) ...
  double _downloadProgress = -1.0;
  bool _isProcessing = false;
  String _downloadedFilePath = '';

  Future<void> _startDownload() async {
    // ... (download logic remains the same) ...
    if (_isProcessing) return;
    final storagePerm = Platform.isAndroid
        ? Permission.manageExternalStorage
        : Permission.photos;
    var status = await storagePerm.status;
    if (!status.isGranted) {
      status = await storagePerm.request();
    }
    if (!status.isGranted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("يجب السماح بإذن التخزين."),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _downloadProgress = 0.0;
    });
    try {
      final Directory? downloadDir =
          await getDownloadsDirectory() ?? await getTemporaryDirectory();
      final filePath =
          "${downloadDir!.path}/app_update_${widget.versionNew}.apk";
      _downloadedFilePath = filePath;
      print("Downloading update to: $filePath");
      await Dio().download(
        widget.linkNew,
        filePath,
        onReceiveProgress: (received, total) {
          if (total > 0 && mounted)
            setState(() => _downloadProgress = received / total);
        },
      );
      if (mounted) {
        setState(() {
          _downloadProgress = 1.0;
          _isProcessing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("اكتمل تنزيل التحديث."),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      print("Download Error: $e");
      if (mounted) {
        setState(() {
          _downloadProgress = -2.0;
          _isProcessing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("فشل تنزيل التحديث: $e"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _openDownloadedFile() async {
    print("Path: $_downloadedFilePath");
    if (_downloadedFilePath.isNotEmpty) {
      final FlutterAppInstaller flutterAppInstaller = FlutterAppInstaller();
      try {
        await flutterAppInstaller.installApk(filePath: _downloadedFilePath);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("تم تثبيت التطبيق بنجاح!"),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        print("Error during installApk: $e");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("فشل في تثبيت التطبيق: $e"),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } else {
      print("Path is empty");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: theme.colorScheme.surface.withOpacity(
        0.9,
      ), // Use surface color
      elevation: 0,
      title: Text(
        "تحديث متوفر (${widget.versionNew})",
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "المميزات الجديدة:",
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.whatnew.isEmpty ? "لا توجد تفاصيل." : widget.whatnew,
              style: TextStyle(
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.9),
              ),
            ),
            const SizedBox(height: 20),
            // --- Download Progress Visual ---
            if (_downloadProgress >= 0 && _downloadProgress < 1.0) ...[
              LinearProgressIndicator(
                value: _downloadProgress,
                backgroundColor: theme.colorScheme.surfaceVariant,
                valueColor: AlwaysStoppedAnimation<Color>(
                  theme.colorScheme.primary,
                ),
                borderRadius: BorderRadius.circular(5), // Rounded progress bar
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  "${(_downloadProgress * 100).toStringAsFixed(0)}%",
                  style: TextStyle(fontSize: 12, color: theme.hintColor),
                ),
              ),
            ] else if (_downloadProgress == 1.0) ...[
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.check_mark_circled_solid,
                      color: Colors.green.shade400,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "اكتمل التنزيل",
                      style: TextStyle(color: Colors.green.shade400),
                    ),
                  ],
                ),
              ),
            ] else if (_downloadProgress == -2.0) ...[
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.xmark_circle_fill,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "فشل التنزيل",
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      actions: [
        TextButton(
          onPressed: _isProcessing ? null : () => Navigator.pop(context),
          child: const Text("إغلاق"),
        ),
        if (_downloadProgress == 1.0)
          FilledButton.icon(
            icon: const Icon(CupertinoIcons.download_circle_fill, size: 18),
            label: const Text("تثبيت الآن"),
            onPressed: () {
              _openDownloadedFile();
            },
          )
        else if (_downloadProgress == -2.0)
          FilledButton.icon(
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text("إعادة المحاولة"),
            onPressed: _isProcessing ? null : _startDownload,
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
            ),
          )
        else
          FilledButton.icon(
            icon: Icon(
              _isProcessing
                  ? CupertinoIcons.hourglass
                  : CupertinoIcons.cloud_download_fill,
              size: 18,
            ),
            label: Text(_isProcessing ? "جاري التنزيل..." : "تنزيل وتثبيت"),
            onPressed: _isProcessing ? null : _startDownload,
          ),
      ],
    );
  }
}
