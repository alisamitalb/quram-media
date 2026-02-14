import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_media/Model/Reciter.dart';
import 'package:quran_media/UI/screens/forDesigner/Readers/Readers.dart';
import 'package:quran_media/UI/widgets/glassyContainer.dart';
import 'package:quran_media/service/AppState.dart';

// --- Styling Constants ---
const double _kBorderRadius = 22.0;

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.listOfReciter,
    required this.audioPlayer,
    required this.appState,
  });

  final AudioPlayer audioPlayer;
  final AppState appState;
  final Future<List<Reciter>> listOfReciter;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late Future<List<Reciter>> _recitersFuture;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _recitersFuture = widget.listOfReciter;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _recitersFuture = _filterReciters(_searchController.text);
    });
  }

  Future<List<Reciter>> _filterReciters(String query) async {
    final reciters = await widget.listOfReciter;
    if (query.isEmpty) return reciters;
    // Improved search to be case-insensitive and check for Arabic characters
    return reciters.where((reciter) {
      final nameLower = reciter.name.toLowerCase();
      final queryLower = query.toLowerCase();
      return nameLower.contains(queryLower);
    }).toList();
  }

  Future<void> _stopRadio(AppState appState) async {
    await widget.audioPlayer.stop();
    appState.isPlayingChange(1);
  }

  void _openMoshafDetails(
    BuildContext context,
    Moshaf moshaf,
    String reciterName,
    AppState appState,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SurahListPage(
          appState: appState,
          audioPlayer: widget.audioPlayer,
          reciterName: reciterName,
          server: moshaf.serverUrl,
          surahList: moshaf.surahNumbers,
        ),
      ),
    );
  }

  void _showMoshafSelectionDialog(
    BuildContext context,
    Reciter reciter,
    AppState appState,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_kBorderRadius),
            ),
            backgroundColor: (isDark ? Colors.grey[900] : Colors.white)
                ?.withOpacity(0.6),
            elevation: 0,
            child: GlassyContainer(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("اختر المصحف", style: theme.textTheme.titleLarge),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  SizedBox(
                    width: double.maxFinite,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: reciter.moshafList.length,
                      itemBuilder: (context, index) {
                        final moshaf = reciter.moshafList[index];
                        return ListTile(
                          title: Center(child: Text(moshaf.name)),
                          onTap: () {
                            Navigator.pop(context);
                            _stopRadio(appState);
                            _openMoshafDetails(
                              context,
                              moshaf,
                              reciter.name,
                              appState,
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _GlassyAppBar(
        child: _GlassySearchBar(controller: _searchController),
      ),
      body: FutureBuilder<List<Reciter>>(
        future: _recitersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CupertinoActivityIndicator(radius: 16));
          } else if (snapshot.hasError) {
            return _buildErrorWidget();
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return _buildEmptyWidget();
          } else {
            return _buildRecitersList(snapshot.data!, widget.appState);
          }
        },
      ),
    );
  }

  Widget _buildRecitersList(List<Reciter> reciters, AppState appState) {
    return ListView.builder(
      padding: EdgeInsets.only(
        top: kToolbarHeight + MediaQuery.of(context).padding.top + 20,
        bottom: 100,
        left: 16,
        right: 16,
      ),
      itemCount: reciters.length,
      itemBuilder: (context, index) {
        final reciter = reciters[index];
        return _ReciterListItem(
          reciter: reciter,
          onTap: () {
            if (reciter.moshafList.length > 1) {
              _showMoshafSelectionDialog(context, reciter, appState);
            } else {
              _stopRadio(appState);
              _openMoshafDetails(
                context,
                reciter.moshafList.first,
                reciter.name,
                appState,
              );
            }
          },
        );
      },
    );
  }

  Widget _buildErrorWidget() {
    return _InfoStateWidget(
      icon: CupertinoIcons.exclamationmark_triangle_fill,
      title: 'حدث خطأ',
      message: 'يرجى التحقق من اتصالك بالإنترنت والمحاولة مرة أخرى.',
      onRetry: () => setState(() => _recitersFuture = widget.listOfReciter),
    );
  }

  Widget _buildEmptyWidget() {
    return _InfoStateWidget(
      icon: CupertinoIcons.search,
      title: 'لا توجد نتائج',
      message: 'لم يتم العثور على قراء بهذا الاسم.',
    );
  }
}

class _ReciterListItem extends StatelessWidget {
  final Reciter reciter;
  final VoidCallback onTap;

  const _ReciterListItem({required this.reciter, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: GlassyContainer(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      CupertinoIcons.person_fill,
                      color: theme.colorScheme.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        reciter.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Icon(
                      CupertinoIcons.chevron_left,
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoStateWidget extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  const _InfoStateWidget({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 60,
            color: theme.colorScheme.onSurface.withOpacity(0.4),
          ),
          const SizedBox(height: 20),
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
          if (onRetry != null) ...[
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

class _GlassyAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget child;
  const _GlassyAppBar({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor.withOpacity(
            isDark ? 0.75 : 0.85,
          ),
          elevation: 0,
          title: child,
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 10);
}

class _GlassySearchBar extends StatelessWidget {
  final TextEditingController controller;
  const _GlassySearchBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassyContainer(
      height: 48,
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 16),
        decoration: InputDecoration(
          hintText: "ابحث عن القارئ...",
          prefixIcon: Icon(
            CupertinoIcons.search,
            color: theme.colorScheme.onSurface.withOpacity(0.6),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.only(bottom: 2, right: 16),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    CupertinoIcons.clear_circled_solid,
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                  ),
                  onPressed: () => controller.clear(),
                )
              : null,
        ),
      ),
    );
  }
}
