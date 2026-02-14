import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_media/Model/PlayModel.dart';
import 'package:quran_media/Model/SurahModel.dart'; // 🔹 مطلوب لجلب نص الآية
import 'package:quran_media/UI/widgets/glassyContainer.dart';
import 'package:quran_media/service/AppState.dart';
import 'package:quran_media/service/apis.dart'; // 🔹 مطلوب لدالة fetchAyah
import 'package:provider/provider.dart';

import '../../../../service/services.dart';

const double _kBorderRadius = 28.0;
const int _estimatedSecondsPerAyah = 7; // 🔹 تقدير وقت تلاوة كل آية (بالثواني)

class FullRadio extends StatefulWidget {
  const FullRadio({
    super.key,
    required this.radioStation,
    required this.audioPlayer,
  });
  final PlayModel radioStation;
  final AudioPlayer audioPlayer;

  @override
  State<FullRadio> createState() => _FullRadioState();
}

class _FullRadioState extends State<FullRadio> with TickerProviderStateMixin {
  late AnimationController _visualizerController;
  double _currentVolume = 1.0;

  // 🔹 متغيرات جديدة لمزامنة الآيات


  @override
  void initState() {
    super.initState();
    _visualizerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    if (widget.audioPlayer.playing) {
      _visualizerController.repeat(reverse: true);
    }
    _currentVolume = widget.audioPlayer.volume;

  }

  @override
  void dispose() {
    _visualizerController.dispose();

    super.dispose();
  }

  /// Loads the initial Ayah and sets up a listener to sync with audio position.

  /// Listens to the audio player's position to update the displayed Ayah.


  /// ✨ NEW: Shows a dialog for the user to select the Surah to sync with.


  void _togglePlay(AppState appState) {
    if (appState.isPlaying == 2) {
      widget.audioPlayer.pause();
      appState.isPlayingChange(1);
      _visualizerController.stop();
    } else {
      widget.audioPlayer.play();
      appState.isPlayingChange(2);
      _visualizerController.repeat(reverse: true);
    }
    var ss = appState.playModel;
    ss.isPlaying = appState.isPlaying == 2;
    appState.selectRadioChange(ss);
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _GlassyAppBar(title: "الإذاعة"),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [Colors.teal.shade900, Colors.black, Colors.blueGrey.shade900]
                : [
                    Colors.blue.shade200,
                    Colors.purple.shade100,
                    Colors.blue.shade100,
                  ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                _AlbumArt(isPlaying: appState.isPlaying == 2),
                const SizedBox(height: 40),
                Text(
                  widget.radioStation.name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                if (appState.isPlaying == 2)
                  _NowPlayingIndicator(controller: _visualizerController),
                const Spacer(),
                _buildPlaybackControls(appState),
                const SizedBox(height: 24),
                _buildVolumeSlider(theme),
                const SizedBox(height: 64),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaybackControls(AppState appState) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          icon: Icon(
            CupertinoIcons.backward_fill,
            size: 28,
            color: Theme.of(context).disabledColor,
          ),
          onPressed: null,
        ),
        _PlayPauseButton(
          isPlaying: appState.isPlaying == 2,
          onTap: () => _togglePlay(appState),
        ),
        IconButton(
          icon: Icon(
            CupertinoIcons.forward_fill,
            size: 28,
            color: Theme.of(context).disabledColor,
          ),
          onPressed: null,
        ),
      ],
    );
  }

  Widget _buildVolumeSlider(ThemeData theme) {
    return Row(
      children: [
        Icon(
          CupertinoIcons.volume_down,
          color: theme.colorScheme.onSurface.withOpacity(0.6),
        ),
        Expanded(
          child: Slider(
            value: _currentVolume,
            onChanged: (value) {
              setState(() => _currentVolume = value);
              widget.audioPlayer.setVolume(value);
            },
            activeColor: theme.colorScheme.primary,
            inactiveColor: theme.colorScheme.primary.withOpacity(0.3),
          ),
        ),
        Icon(
          CupertinoIcons.volume_up,
          color: theme.colorScheme.onSurface.withOpacity(0.6),
        ),
      ],
    );
  }}

/// A new widget to display the synchronized Ayah text.
class _AyahDisplay extends StatelessWidget {
  final Ayah? ayah;
  final bool isLoading;

  const _AyahDisplay({required this.ayah, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surahName = (ayah != null && ayah!.surah > 0)
        ? "سورة ${surahs[ayah!.surah - 1]['name']}"
        : "";
    final ayahNumber = (ayah != null && ayah!.ayah > 0)
        ? " - آية ${ayah!.ayah}"
        : "";

    return GlassyContainer(
      height: 120,
      padding: const EdgeInsets.all(16),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: isLoading
            ? const CupertinoActivityIndicator(key: ValueKey('loader'))
            : Column(
                key: ValueKey(ayah?.text ?? ''),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "$surahName$ayahNumber",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Text(
                        ayah?.text ?? '',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontFamily: 'Uthmanic',
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// ✨ NEW: A dialog for selecting a Surah to sync with.
class _SurahSelectionDialog extends StatefulWidget {
  final Function(int) onSurahSelected;
  const _SurahSelectionDialog({required this.onSurahSelected});

  @override
  __SurahSelectionDialogState createState() => __SurahSelectionDialogState();
}

class __SurahSelectionDialogState extends State<_SurahSelectionDialog> {
  List<Map<String, dynamic>> _filteredSurahs = surahs;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final query = _searchController.text.toLowerCase();
      setState(() {
        _filteredSurahs = surahs.where((s) {
          return s['name'].toLowerCase().contains(query) ||
              s['id'].toString().contains(query);
        }).toList();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_kBorderRadius),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GlassyContainer(
          height: MediaQuery.of(context).size.height * 0.7,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text("مزامنة مع سورة", style: theme.textTheme.titleLarge),
              const SizedBox(height: 16),
              _GlassySearchBar(
                controller: _searchController,
                hintText: "ابحث عن سورة...",
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: _filteredSurahs.length,
                  itemBuilder: (context, index) {
                    final surah = _filteredSurahs[index];
                    return ListTile(
                      title: Text("سورة ${surah['name']}"),
                      leading: Text("${surah['id']}"),
                      onTap: () => widget.onSurahSelected(surah['id']),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ✨ NEW: A dialog to simulate voice search for an Ayah.
class _VoiceSearchDialog extends StatefulWidget {
  final Function(int) onSurahFound;
  const _VoiceSearchDialog({required this.onSurahFound});

  @override
  __VoiceSearchDialogState createState() => __VoiceSearchDialogState();
}

class __VoiceSearchDialogState extends State<_VoiceSearchDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  var _state = _SearchState.listening;

  // Simulated result
  final String _foundAyahText =
      "اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ...";
  final String _foundLocation = "آية الكرسي، سورة البقرة";
  final int _foundSurahId = 2;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    // Simulate listening then finding a result
    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _state = _SearchState.resultFound);
        _animationController.stop();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_kBorderRadius),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GlassyContainer(
          padding: const EdgeInsets.all(24),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: _state == _SearchState.listening
                ? _buildListeningUI(theme)
                : _buildResultUI(theme),
          ),
        ),
      ),
    );
  }

  Widget _buildListeningUI(ThemeData theme) {
    return Column(
      key: const ValueKey('listening'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text("استمع الآن...", style: theme.textTheme.titleLarge),
        const SizedBox(height: 24),
        AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            final size = 80 + (_animationController.value * 20);
            return Icon(
              CupertinoIcons.mic_fill,
              size: size,
              color: theme.colorScheme.primary.withOpacity(0.8),
            );
          },
        ),
        const SizedBox(height: 24),
        Text(
          "جاري البحث عن الآية التي يتم تلاوتها",
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildResultUI(ThemeData theme) {
    return Column(
      key: const ValueKey('result'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text("تم العثور على الآية", style: theme.textTheme.titleLarge),
        const SizedBox(height: 16),
        Text(
          '"$_foundAyahText"',
          style: theme.textTheme.bodyLarge?.copyWith(fontFamily: 'Uthmanic'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          _foundLocation,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          icon: const Icon(CupertinoIcons.tuningfork),
          label: const Text('مزامنة مع هذه السورة'),
          onPressed: () => widget.onSurahFound(_foundSurahId),
        ),
      ],
    );
  }
}

enum _SearchState { listening, resultFound }

class _AlbumArt extends StatelessWidget {
  final bool isPlaying;
  const _AlbumArt({required this.isPlaying});

  @override
  Widget build(BuildContext context) {
    return GlassyContainer(
      width: 220,
      height: 220,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: isPlaying
              ? [
                  BoxShadow(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withOpacity(0.4),
                    blurRadius: 30,
                    spreadRadius: 5,
                  ),
                ]
              : [],
        ),
        child: const Icon(
          CupertinoIcons.radiowaves_right,
          size: 100,
          color: Colors.white,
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
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.colorScheme.primary,
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.primary.withOpacity(0.5),
              blurRadius: 15,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Center(
          child: Icon(
            isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
            color: theme.colorScheme.onPrimary,
            size: 40,
          ),
        ),
      ),
    );
  }
}

class _NowPlayingIndicator extends StatelessWidget {
  final AnimationController controller;
  const _NowPlayingIndicator({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final middle = index == 2;
        final outer = index == 0 || index == 4;
        return AnimatedBuilder(
          animation: controller,
          builder: (context, child) {
            return Container(
              width: 4,
              height: 6 + (middle ? 12 : (outer ? 4 : 8)) * controller.value,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          },
        );
      }),
    );
  }
}

class _GlassyAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  const _GlassyAppBar({required this.title});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _GlassySearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  const _GlassySearchBar({required this.controller, required this.hintText});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassyContainer(
      height: 48,
      padding: const EdgeInsets.only(left: 8),
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 16),
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: Icon(
            CupertinoIcons.search,
            color: theme.colorScheme.onSurface.withOpacity(0.6),
          ),
          border: InputBorder.none,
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
