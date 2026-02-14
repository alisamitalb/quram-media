     import 'dart:io';
import 'dart:ui'; // Required for ImageFilter
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio/just_audio.dart';
import 'package:marquee/marquee.dart';
import 'package:quran_media/UI/screens/EditPRO.dart';
import 'package:quran_media/UI/screens/MySettings.dart';
import 'package:quran_media/UI/screens/editPage.dart';
import 'package:quran_media/UI/screens/forDesigner/Radios/FullRadio.dart';
import 'package:quran_media/UI/screens/forDesigners.dart';
import 'package:quran_media/UI/screens/proEdit.dart';
import 'package:quran_media/UI/screens/videoPlayerScreen.dart';
import 'package:quran_media/UI/widgets/glassyContainer.dart';
import 'package:quran_media/service/AppState.dart';
import 'package:quran_media/service/apis.dart';
import 'package:quran_media/service/services.dart';

import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:quran_library/quran.dart';




const double _kGlassBlur = 15.0;
const double _kBorderRadius = 24.0;

Future<List<FileSystemEntity>> getVideoFiles() async {
  try {
    final String videoDirPath = await getAppStoragePath();
    final videoDir = Directory("$videoDirPath/final/");
    if (await videoDir.exists()) {
      List<FileSystemEntity> files = videoDir.listSync().where((entity) {
        return (entity is File &&
                   (entity.path.toLowerCase().endsWith('.png') ||
                    entity.path.toLowerCase().endsWith('.mp4') ||
                    entity.path.toLowerCase().endsWith('.mp3'))) ||
                  (entity is Directory &&
                entity.path.toLowerCase().split("/").last.startsWith('images'));
      }).toList();

      return files;

    }
  } catch (e) {
    print("Error getting video files: $e");
  }
  return [];
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar', null);
  await Firebase.initializeApp();
  await createAppFolders();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ModernQuranApp(),),
    ),
  );
}

class ModernQuranApp extends StatelessWidget {
  const ModernQuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        return MaterialApp(

          title: 'قران ميديا',
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          themeMode: appState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: const Directionality(
            textDirection: TextDirection.ltr,
            child: HomePage(),
          ),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final seedColor = isDark ? Colors.tealAccent : Colors.blue;
    final scaffoldColor = isDark
        ? const Color(0xFF121212)
        : const Color(0xFFF5F5F7);

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'effra',
      colorScheme: ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: brightness,
        primary: isDark ? Colors.tealAccent.shade400 : Colors.blue.shade600,
        background: scaffoldColor,
      ),
      scaffoldBackgroundColor: scaffoldColor,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: isDark ? Colors.white : Colors.black87,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        selectedItemColor: seedColor,
        unselectedItemColor: isDark
            ? Colors.grey.shade400
            : Colors.grey.shade600,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {


  final DatabaseReference _databaseReference = FirebaseDatabase.instance.ref();
  late final AudioPlayer _audioPlayer;
  late final TabController tabController;
  final GlobalKey _addButtonKey = GlobalKey();

  String _whatIsNew = '';
  String _updateLink = '';
  String _versionNew = "0.0.0";
  String _versionOld = "0.0.0";
  bool _isLoadingUpdateInfo = true;

  Future<List<FileSystemEntity>>? _videoFilesFuture;
  final Map<String, Future<String?>> _thumbnailFutures = {};

  @override
  void initState() {
    super.initState();

    tabController = TabController(length: 2, vsync: this);
    _audioPlayer = AudioPlayer();
    _fetchUpdateInfo();
    _refreshVideoList();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchUpdateInfo() async {
    // Fetches update information from Firebase
    try {
      final event = await _databaseReference.child('ubdate').once();
      final snapshot = event.snapshot;
      if (mounted && snapshot.exists && snapshot.value is Map) {
        final data = Map<String, dynamic>.from(snapshot.value as Map);
        setState(() {
          _whatIsNew = data['whatNew']?.toString() ?? 'لا توجد معلومات تحديث';
          _updateLink = data['link']?.toString() ?? '';
          _versionNew = data['version']?.toString() ?? _versionOld;
        });
      }
    } catch (e) {
      print("Error fetching update data: $e");
      if (mounted) setState(() => _whatIsNew = 'خطأ في تحميل البيانات');
    } finally {
      if (mounted) setState(() => _isLoadingUpdateInfo = false);
    }
  }

  Future<void> _refreshVideoList() async {
    setState(() {
      _videoFilesFuture = getVideoFiles();
      _thumbnailFutures.clear();
    });
  }

  Future<String?> _generateThumbnail(String videoPath) async {
    if (_thumbnailFutures.containsKey(videoPath)) {
      return _thumbnailFutures[videoPath];
    }
    final future = _generateThumbnailInternal(videoPath);
    _thumbnailFutures[videoPath] = future;
    return future;
  }

  Future<String?> _generateThumbnailInternal(String videoPath) async {
    if (!await File(videoPath).exists()) return null;

    String videoFileName = videoPath.split(Platform.pathSeparator).last;
    String safeFileName = videoFileName.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );
    final tempDir = await getTemporaryDirectory();
    String thumbnailPath = "${tempDir.path}/${safeFileName}_thumb.jpg";
    final thumbnailFile = File(thumbnailPath);

    if (await thumbnailFile.exists()) return thumbnailPath;

    final String command =

        "-i \"$videoPath\" -ss 00:00:01 -vframes 1 -q:v 5 -y \"$thumbnailPath\"";
    final FFmpegSession session = await FFmpegKit.execute(command);
    final ReturnCode? returnCode = await session.getReturnCode();

    if (ReturnCode.isSuccess(returnCode) &&
        await thumbnailFile.exists() &&
        await thumbnailFile.length() > 0) {
      return thumbnailPath;
    } else {
      print("Thumbnail generation failed. RC: ${returnCode?.getValue()}");
      if (await thumbnailFile.exists()) await thumbnailFile.delete();
      return null;
    }
  }

  void _openGlassMenu(AppState appState) {
    final RenderBox? renderBox =
        _addButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;
    showGlassMenu(
      context,
      appState,
      _audioPlayer,
      buttonPosition: offset,
      buttonSize: size,
    );
  }




  void _playVideo(String videoPath) {
    final appState = Provider.of<AppState>(context, listen: false);
    if (appState.isPlaying > 0) appState.audioPlayerChange(_audioPlayer, 2);

    Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => VideoPlayerScreen(videoPath: videoPath),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }
  var  pageIndex=1;
  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    _versionOld = appState.version;
    if (_versionNew == "0.0.0") _versionNew = _versionOld;
    final bool hasUpdate = _versionOld != _versionNew && !_isLoadingUpdateInfo;

    return Scaffold(
      extendBody: true, // Allow body to go behind the nav bar
      appBar: _buildAppBar(context, appState),
  //  body: SafeArea(child: EditPRO(appState: appState),)

      body: _buildMainContent(appState),
     bottomNavigationBar: _buildBottomControls(context, appState, hasUpdate),
    );
  }

  AppBar _buildAppBar(BuildContext context, AppState appState) {
    return AppBar(
      title: const Text(
        "قران ميديا",
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
      ),
      actions: [
        if (appState.mainSelect == 0)
          IconButton(
            key: _addButtonKey,
            tooltip: "إنشاء مشروع جديد",
            icon: const Icon(CupertinoIcons.add),
            onPressed: () => _openGlassMenu(appState),
          ),

        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildMainContent(AppState appState) {
    return IndexedStack(

      index: appState.mainSelect,
      children: [

        RefreshIndicator(
          onRefresh: _refreshVideoList,
          child: _buildVideoListPage(appState),
        ),
        ForDesigners(audioPlayer: _audioPlayer, tabController: tabController),
        MySettings(
          versionOLD: _versionOld,
          versionNew: _versionNew,
          LinkNew: _updateLink,
          whatnew: _whatIsNew,
        ),
      ],
    );
  }

  Widget _buildVideoListPage(AppState appState) {
    return FutureBuilder<List<FileSystemEntity>>(

      future: _videoFilesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CupertinoActivityIndicator());
        }
        if (snapshot.hasError) {
          return _buildEmptyState(
            icon: CupertinoIcons.exclamationmark_triangle,
            title: "حدث خطأ",
            message: "لم نتمكن من تحميل المشاريع.",
          );
        }
        final files = snapshot.data;
        if (files == null || files.isEmpty) {
          return _buildEmptyState(
            icon: CupertinoIcons.film,
            title: "لا توجد مشاريع",
            message: "اضغط على زر '+' لبدء مشروع جديد.",
          );
        }
        final reversedFiles = files.reversed.toList();
        return  ListView.builder(
          padding: const EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 120,
          ),
          itemCount: reversedFiles.length,
          itemBuilder: (context, index) {
            final file = reversedFiles[index];
            final fileInfo = extractFileInfo(file.path.split('/').last);
            final surah = fileInfo['surah'] ?? '';
            final reciterId = fileInfo['reciter'] ?? '';
            final reciter = getReciterById(reciterId);
            String readerName = reciter?['name'] ?? file.path.split('/').last;
            if (reciterId == "you") {
              readerName = "بصوت تم تسجيله";
            }
            if (reciterId=='مجلد صور')
             { readerName = 'مجلد صور';}else if(reciterId=="فيديو معدل"){
              readerName = 'فيديو معدل';
            }else if (reciterId=="صورة"){
              readerName = 'صورة';
            }

            final surahIndex = int.tryParse(surah) ?? 1;
            final surahName = surahs.length >= surahIndex
                ? surahs[surahIndex - 1]['name'] ?? ''
                : '';

            return _VideoListItem(
              file: file,
              thumbnailFuture: _generateThumbnail(file.path),
              surahName: surahName,
              readerName: readerName,
              fromAyah: fileInfo['fromAyah'] ?? '',
              toAyah: fileInfo['toAyah'] ?? '',
              onTap: () => _playVideo(file.path),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 60,
              color: theme.colorScheme.onSurface.withOpacity(0.4),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomControls(
    BuildContext context,
    AppState appState,
    bool hasUpdate,
  ) {
    final bool showMiniPlayer =
        appState.isPlaying == 1 || appState.isPlaying == 2;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (showMiniPlayer)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: _buildMiniPlayer(context, appState),
          ),

            _buildBlurredBottomNavBar(context, appState, hasUpdate) ,


      ],
    );
  }

  Widget _buildBlurredBottomNavBar(
    BuildContext context,
    AppState appState,
    bool hasUpdate,
  ) {

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return
GlassyContainer(
    borderRadiusValue: 0,
    child:
  NavigationBar(
  backgroundColor:  theme.colorScheme.background.withOpacity(0.4),
  indicatorColor: theme.colorScheme.primary.withOpacity(0.2),
  selectedIndex: appState.mainSelect,
  onDestinationSelected: appState.mainSelectChange,
  destinations: [
    const NavigationDestination(
      icon: Icon(CupertinoIcons.home),
      label: 'الرئيسية',
    ),
    const NavigationDestination(
      icon: Icon(CupertinoIcons.headphones),
      label: 'للإستماع',
    ),
    NavigationDestination(
      icon: hasUpdate
          ? Badge(child: const Icon(CupertinoIcons.settings))
          : const Icon(CupertinoIcons.settings),
      label: 'الإعدادات',
    ),
  ],


          ));
  }

  Widget _buildMiniPlayer(BuildContext context, AppState appState) {
    final theme = Theme.of(context);
    final isRadio = appState.playModel.isRadio;
    final title = appState.playModel.name;

    return GlassyContainer(
      height: 65,
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Icon(
            isRadio
                ? CupertinoIcons.radiowaves_left
                : CupertinoIcons.music_note_2,
            color: theme.colorScheme.primary,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: isRadio && appState.playModel.url.isNotEmpty
                  ? () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => FullRadio(
                          radioStation: appState.playModel,
                          audioPlayer: _audioPlayer,
                        ),
                      ),
                    )
                  : null,
              child: Marquee(
                text: title,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                velocity: 40.0,
                blankSpace: 30,
                pauseAfterRound: const Duration(seconds: 2),
                fadingEdgeStartFraction: 0.1,
                fadingEdgeEndFraction: 1.0,
                crossAxisAlignment: CrossAxisAlignment.center,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            iconSize: 36,
            tooltip: appState.isPlaying == 2 ? "إيقاف مؤقت" : "تشغيل",
            icon: Icon(
              appState.isPlaying == 2
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_filled_rounded,
              color: theme.colorScheme.primary,
            ),
            onPressed: () {
              if (appState.isPlaying == 2) {
                appState.audioPlayerChange(_audioPlayer, 1);
              } else {
                appState.audioPlayerChange(_audioPlayer, 0);
              }
            },
          ),
        ],
      ),
    );
  }
}

// --- Custom Glassy Widgets ---



class _VideoListItem extends StatelessWidget {
  final FileSystemEntity file;
  final Future<String?> thumbnailFuture;
  final String surahName;
  final String readerName;
  final String fromAyah;
  final String toAyah;
  final VoidCallback onTap;

  const _VideoListItem({
    required this.file,
    required this.thumbnailFuture,
    required this.surahName,
    required this.readerName,
    required this.fromAyah,
    required this.toAyah,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isFolder = file is Directory;
    final isImage = file.path.endsWith(".png");

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withOpacity(
                  isDark ? 0.1 : 0.4,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withOpacity(0.1),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: [
                  _buildThumbnail(context, isFolder, isImage),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                         ( 'سورة $surahName'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          readerName,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.7),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                    Text(
                     isImage?
                     convertToArabicNumbers("$fromAyah")
                         :
                     convertToArabicNumbers("$fromAyah-$toAyah")
                     ,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary.withOpacity(0.8),
                        fontSize: Theme.of(context).textTheme.titleLarge!.fontSize,
                        fontFamily: "elgreep"
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(BuildContext context, bool isFolder, bool isImage) {
    IconData placeholderIcon;
    if (isFolder)
      placeholderIcon = CupertinoIcons.folder_fill;
    else if (file.path.endsWith(".png"))
      placeholderIcon = CupertinoIcons.photo;
    else if (file.path.endsWith(".mp3"))
      placeholderIcon = CupertinoIcons.speaker_2_fill;
    else
      placeholderIcon = CupertinoIcons.film_fill;
    Widget placeholder = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        placeholderIcon,
        color: Theme.of(context).colorScheme.primary,
        size: 28,
      ),
    );

    if (isFolder) return placeholder;
    if (isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          File(file.path),
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => placeholder,
        ),
      );
    }
    return FutureBuilder<String?>(
      future: thumbnailFuture,
      builder: (context, thumbSnapshot) {
        if (thumbSnapshot.connectionState == ConnectionState.done &&
            thumbSnapshot.data != null) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12.0),
            child: Image.file(
              File(thumbSnapshot.data!),
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => placeholder,
            ),
          );
        }
        return placeholder;
      },
    );
  }
}

void showGlassMenu(
  BuildContext context,
  AppState appState,
  AudioPlayer audioPlayer, {
  required Offset buttonPosition,
  required Size buttonSize,
}) {
  showGeneralDialog(
    context: context,
    barrierColor: Colors.black.withOpacity(0.3),
    transitionDuration: const Duration(milliseconds: 350),
    barrierDismissible: true,
    barrierLabel: 'Glass Menu',
    pageBuilder: (context, animation, secondaryAnimation) {
      // FIX: Wrap the content with a Material widget to provide the necessary context for InkWell.
      return Wrap(
children: [GlassMenuContent(appState: appState, audioPlayer: audioPlayer)],
        // color: Colors.transparent,
        // child: GlassMenuContent(appState: appState, audioPlayer: audioPlayer),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      double targetLeft =
          buttonPosition.dx - 280 + buttonSize.width; // Align right
      if (targetLeft < 16)
        targetLeft = 16; // Ensure it doesn't go off-screen left

      return Stack(
        children: [
          Positioned(
            left: targetLeft,
            top: buttonPosition.dy + buttonSize.height + 10,
            child: ScaleTransition(
              alignment: Alignment.topRight,
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutBack,
              ),
              child: FadeTransition(opacity: animation, child: child),
            ),
          ),
        ],
      );
    },
  );
}
class GlassMenuContent extends StatelessWidget {
  final AppState appState;
  final AudioPlayer audioPlayer;

  const GlassMenuContent({
    super.key,
    required this.appState,
    required this.audioPlayer,
  });
  @override
  Widget build(BuildContext context) {
    // To enable the InkWell splash effect, we need a Material ancestor.
    return  GlassyContainer(
        width: 280,
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _glassMenuItem(
              context,
              "فيديو",
              CupertinoIcons.video_camera_solid,
              TypeProject.video,
            ),
            _glassMenuItem(
              context,
              "صور",
              CupertinoIcons.photo_on_rectangle,
              TypeProject.photos,
            ),
            _glassMenuItem(
              context,
              "صوتية",
              CupertinoIcons.music_note_2,
              TypeProject.audio,
            ),
            _glassMenuItem(
              context,
              "صوتي",
              CupertinoIcons.waveform,
              TypeProject.myAudio,
            ),
            const Divider(
              height: 1,
              indent: 16,
              endIndent: 16,
              color: Colors.white24,
            ),
            _glassMenuItem(
              context,
              "تعديل",
              CupertinoIcons.pencil,
              TypeProject.edit,
            ),
            _glassMenuItem(
              context,
              "إحترافي",
              Icons.layers,
              TypeProject.pro,
            ),
          ],

      ),
    );
  }
  Widget _glassMenuItem(
    BuildContext context,
    String text,
    IconData icon,
    TypeProject mode,
  ) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () {

        Navigator.of(context).pop(); // Close the menu first
        if (mode == TypeProject.pro) {
          appState.changeSelectType(mode);

          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => Directionality(
                textDirection: TextDirection.ltr,
                child: EditPRO(appState: appState),
              ),
            ),
          );
        }
        else{
          appState.changeSelectType(mode);

          // ✨ NEW: Reset the state for the new project
          // This ensures you start with a clean slate.
          appState.resetProjectState();

          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => Directionality(
                textDirection: TextDirection.rtl,
                child: Editpage(
                  audioPlayer: audioPlayer,
                  mode: mode,
                  appState: appState,
                ),
              ),
            ),
          );
        }

      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 24),
            const SizedBox(width: 16),
            Text(
              text,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}