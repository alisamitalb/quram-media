import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_media/Model/RadioStation.dart';
import 'package:quran_media/UI/widgets/glassyContainer.dart';
import 'package:quran_media/service/AppState.dart';

// --- Styling Constants ---
const double _kBorderRadius = 22.0;

class RadioPage extends StatefulWidget {
  const RadioPage({
    super.key,
    required this.audioPlayer,
    required this.appState,
    required this.listOfRadio,
  });

  final AudioPlayer audioPlayer;
  final AppState appState;
  final Future<List<RadioStation>> listOfRadio;

  @override
  State<RadioPage> createState() => _RadioPageState();
}

class _RadioPageState extends State<RadioPage> {
  late Future<List<RadioStation>> _stationsFuture;
  List<RadioStation> _allStations = [];
  List<RadioStation> _filteredStations = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _stationsFuture = widget.listOfRadio;
    _stationsFuture.then((stations) {
      if (mounted) {
        setState(() {
          _allStations = stations;
          _filteredStations = stations;
        });
      }
    });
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
      _filteredStations = _allStations.where((station) {
        return station.name.toLowerCase().contains(query);
      }).toList();
    });
  }

  Future<void> _togglePlay(RadioStation station, AppState appState) async {
    final playModel = appState.playModel;
    final isCurrentlyPlayingThis =
        playModel.url == station.url && playModel.isPlaying;

    try {
      if (isCurrentlyPlayingThis) {
        await widget.audioPlayer.pause();
        appState.isPlayingChange(1);
        playModel.isPlaying = false;
      } else {
        await widget.audioPlayer.setUrl(station.url);
        widget.audioPlayer.play();

        appState.isPlayingChange(2);
        playModel.isPlaying = true;
        playModel.isRadio = true;
        playModel.name = station.name;
        playModel.url = station.url;
      }
      appState.selectRadioChange(playModel);
    } catch (e) {
      print("Error playing radio: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('خطأ في تشغيل الراديو!')));
    }
  }

  @override
  Widget build(BuildContext context) {
    // This widget is now a self-contained unit with search and list.
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: _GlassySearchBar(controller: _searchController),
        ),
        Expanded(
          child: FutureBuilder<List<RadioStation>>(
            future: _stationsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CupertinoActivityIndicator(radius: 16),
                );
              } else if (snapshot.hasError) {
                return _buildErrorWidget();
              } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return _buildEmptyWidget();
              } else {
                return _buildRadioList(_filteredStations, widget.appState);
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRadioList(List<RadioStation> radioStations, AppState appState) {
    if (radioStations.isEmpty) {
      return _buildEmptyWidget(isSearchResult: true);
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      itemCount: radioStations.length,
      itemBuilder: (context, index) {
        final station = radioStations[index];
        final playModel = appState.playModel;
        final bool isPlaying =
            playModel.url == station.url && playModel.isPlaying;

        return _RadioListItem(
          station: station,
          isPlaying: isPlaying,
          onTap: () => _togglePlay(station, appState),
        );
      },
    );
  }

  Widget _buildErrorWidget() {
    return _InfoStateWidget(
      icon: CupertinoIcons.exclamationmark_triangle_fill,
      title: 'حدث خطأ',
      message: 'يرجى التحقق من اتصالك بالإنترنت والمحاولة مرة أخرى.',
      onRetry: () => setState(() => _stationsFuture = widget.listOfRadio),
    );
  }

  Widget _buildEmptyWidget({bool isSearchResult = false}) {
    return _InfoStateWidget(
      icon: isSearchResult
          ? CupertinoIcons.search
          : CupertinoIcons.radiowaves_right,
      title: isSearchResult ? 'لا توجد نتائج' : 'لا توجد محطات',
      message: isSearchResult
          ? 'لم يتم العثور على محطات بهذا الاسم.'
          : 'لا توجد محطات إذاعية متاحة حاليًا.',
    );
  }
}

class _RadioListItem extends StatelessWidget {
  final RadioStation station;
  final bool isPlaying;
  final VoidCallback onTap;

  const _RadioListItem({
    required this.station,
    required this.isPlaying,
    required this.onTap,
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
            onTap: onTap,
            borderRadius: BorderRadius.circular(_kBorderRadius),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.radiowaves_right,
                    color: theme.colorScheme.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      station.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (isPlaying) _NowPlayingIndicator(),
                  const SizedBox(width: 8),
                  _PlayPauseButton(isPlaying: isPlaying, onTap: onTap),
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

class _NowPlayingIndicator extends StatefulWidget {
  @override
  __NowPlayingIndicatorState createState() => __NowPlayingIndicatorState();
}

class __NowPlayingIndicatorState extends State<_NowPlayingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(3, (index) {
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Container(
              width: 3,
              height: 4 + (index == 1 ? 8 : 4) * _controller.value,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            );
          },
        );
      }),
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
          hintText: "ابحث عن إذاعة...",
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
