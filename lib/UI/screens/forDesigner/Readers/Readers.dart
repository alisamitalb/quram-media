import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'package:quran_media/UI/widgets/glassyContainer.dart';
import 'package:quran_media/service/AppState.dart';
import 'package:quran_media/service/apis.dart'; // Assuming surahs list is here

// --- Styling Constants ---

const double _kBorderRadius = 22.0;

class SurahListPage extends StatefulWidget {
  final String reciterName;
  final String server;
  final List<int> surahList;
  final AudioPlayer audioPlayer;
  final AppState appState;

  const SurahListPage({
    super.key,
    required this.reciterName,
    required this.server,
    required this.surahList,
    required this.audioPlayer,
    required this.appState,
  });

  @override
  _SurahListPageState createState() => _SurahListPageState();
}

class _SurahListPageState extends State<SurahListPage> {
  List<int> _filteredSurahNumbers = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredSurahNumbers = widget.surahList;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredSurahNumbers = widget.surahList;
      } else {
        _filteredSurahNumbers = widget.surahList.where((surahNum) {
          final surahName = surahs[surahNum - 1]["name"].toLowerCase();
          return surahName.contains(query) ||
              surahNum.toString().contains(query);
        }).toList();
      }
    });
  }

  Future<void> _playAudio(String url, int surahIndex) async {
    final appState = widget.appState;
    final playModel = appState.playModel;
    final isCurrentlyPlayingThis = playModel.url == url && playModel.isPlaying;

    try {
      if (isCurrentlyPlayingThis) {
        await widget.audioPlayer.pause();
        playModel.isPlaying = false;
      } else {
        await widget.audioPlayer.setUrl(url);
        widget.audioPlayer.play();
        playModel.isPlaying = true;
        playModel.isRadio = false;
        playModel.name =
            "${widget.reciterName} - سورة ${surahs[surahIndex]["name"]}";
        playModel.url = url;
      }
      appState.selectRadioChange(
        playModel,
      ); // This will trigger a rebuild via Provider
    } catch (e) {
      print("Error playing audio: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('خطأ في تشغيل الصوت!')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _GlassyAppBar(
        title: widget.reciterName,
        child: _GlassySearchBar(controller: _searchController),
      ),
      body: _buildSurahList(),
    );
  }

  Widget _buildSurahList() {
    if (_filteredSurahNumbers.isEmpty) {
      return _InfoStateWidget(
        icon: CupertinoIcons.search,
        title: 'لا توجد نتائج',
        message: 'لم يتم العثور على سور بهذا الاسم.',
      );
    }

    return ListView.builder(
      padding: EdgeInsets.only(
        top:
            kToolbarHeight +
            MediaQuery.of(context).padding.top +
            70, // Space for AppBar and SearchBar
        bottom: 100,
        left: 16,
        right: 16,
      ),
      itemCount: _filteredSurahNumbers.length,
      itemBuilder: (context, index) {
        final surahNumber = _filteredSurahNumbers[index];
        final surahInfo = surahs[surahNumber - 1];
        final url =
            "${widget.server}${surahNumber.toString().padLeft(3, '0')}.mp3";
        final playModel = widget.appState.playModel;
        final bool isPlaying = playModel.url == url && playModel.isPlaying;

        return _SurahListItem(
          surahName: "سورة ${surahInfo["name"]}",
          surahInfo: "الآيات: ${surahInfo["ayahs"]}",
          isPlaying: isPlaying,
          onPlayPause: () => _playAudio(url, surahNumber - 1),
          onFavorite: () {
            // Placeholder for favorite functionality
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تمت إضافة ${surahInfo["name"]} إلى المفضلة'),
              ),
            );
          },
          onDownload: () {
            // Placeholder for download functionality
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('بدء تحميل سورة ${surahInfo["name"]}')),
            );
          },
        );
      },
    );
  }
}

class _SurahListItem extends StatelessWidget {
  final String surahName;
  final String surahInfo;
  final bool isPlaying;
  final VoidCallback onPlayPause;
  final VoidCallback onFavorite;
  final VoidCallback onDownload;

  const _SurahListItem({
    required this.surahName,
    required this.surahInfo,
    required this.isPlaying,
    required this.onPlayPause,
    required this.onFavorite,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: GlassyContainer(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPlayPause,
            borderRadius: BorderRadius.circular(_kBorderRadius),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  _PlayPauseButton(isPlaying: isPlaying, onTap: onPlayPause),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          surahName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          surahInfo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      CupertinoIcons.heart,
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                    onPressed: onFavorite,
                    tooltip: 'إضافة للمفضلة',
                  ),
                  IconButton(
                    icon: Icon(
                      CupertinoIcons.arrow_down_to_line,
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                    onPressed: onDownload,
                    tooltip: 'تحميل',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onTap;
  const _PlayPauseButton({required this.isPlaying, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isPlaying
              ? theme.colorScheme.primary
              : theme.colorScheme.primary.withOpacity(0.1),
        ),
        child: Center(
          child: Icon(
            isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
            color: isPlaying
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.primary,
            size: 24,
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

  // ignore: unused_element_parameter
  const _InfoStateWidget({
    required this.icon,
    required this.title,
    required this.message,
    // ignore: unused_element_parameter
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
  final String title;
  final Widget child;
  const _GlassyAppBar({required this.title, required this.child});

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
          title: Text(title),
          centerTitle: true,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + 70);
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
          hintText: "ابحث عن السورة...",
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
