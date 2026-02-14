// ignore_for_file: unused_element, unnecessary_cast

import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_media/Model/RadioStation.dart';
import 'package:quran_media/Model/Reciter.dart';
import 'package:quran_media/UI/screens/forDesigner/Radios/RadioPage.dart';
import 'package:quran_media/UI/screens/forDesigner/Readers/ReaderPage.dart';
import 'package:quran_media/UI/screens/forDesigner/Readers/Readers.dart';
import 'package:quran_media/UI/widgets/forDesigner/ReciterCard.dart';
import 'package:quran_media/service/AppState.dart';
import 'package:provider/provider.dart';
import '../../service/services.dart';

class ForDesigners extends StatefulWidget {
  const ForDesigners({
    Key? key,
    required this.audioPlayer,
    required this.tabController,
  }) : super(key: key);
  final AudioPlayer audioPlayer;
  final TabController tabController;
  @override
  State<ForDesigners> createState() => _ForDesignersState();
}

class _ForDesignersState extends State<ForDesigners> {
  late Future<List<Reciter>> _recitersFuture;
  late Future<List<RadioStation>> _radioStationsFuture;
  late AudioPlayer _audioPlayer;

  @override
  void initState() {
    super.initState();
    _recitersFuture = fetchRecitersData();
    _radioStationsFuture = fetchRadioData() as Future<List<RadioStation>>;
    _audioPlayer = widget.audioPlayer;
  }

  Future<void> _playRadio(uri, AppState appState) async {
    try {
      await _audioPlayer.setUrl(uri);
      await _audioPlayer.play();
      appState.isPlayingChange(2);
      appState.changeShowInfo(2);
      Future.delayed(Duration(seconds: 30), () {
        appState.changeShowInfo(1);
      });
    } catch (e) {
      print("Error playing radio: $e");
    }
  }

  Future<void> _stopRadio(AppState appState) async {
    await _audioPlayer.stop();
    appState.isPlayingChange(1);
    Future.delayed(Duration(seconds: 30), () {
      appState.changeShowInfo(1);
    });
  }

  Future<List<Reciter>> fetchRecitersData() async {
    try {
      final String data = await rootBundle.loadString('assets/readers.json');
      final Map<String, dynamic> jsonData = json.decode(data);
      final List<dynamic> recitersJson = jsonData['reciters'];
      return recitersJson.map((json) => Reciter.fromJson(json)).toList();
    } catch (e) {
      print('Error loading or parsing readers data: $e');
      throw Exception('فشل تحميل بيانات القراء');
    }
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
          audioPlayer: _audioPlayer,
          reciterName: reciterName,
          server: moshaf.serverUrl,
          surahList: moshaf.surahNumbers,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var appState = Provider.of<AppState>(context);
    return Scaffold(
    /*  appBar: TabBar(
        controller: widget.tabController,
        tabs: [
          Tab(text: "الراديو"),
          Tab(text: "القراء"),
        ],
      ),*/

      body: /*TabBarView(
        controller: widget.tabController,
        children: [*/
          Directionality(
            textDirection: TextDirection.rtl,
            child: RadioPage(
              audioPlayer: _audioPlayer,
              appState: appState,
              listOfRadio: _radioStationsFuture,
            ),
          ),

        /*  Directionality(
            textDirection: TextDirection.rtl,
            child: ReaderPage(
              audioPlayer: _audioPlayer,
              appState: appState,
              listOfReciter: _recitersFuture,
            ),
          ),
       ],
      ),*/
    );
  }

  /* GridView(
  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 1,
  mainAxisSpacing: 20,
  crossAxisSpacing: 20,
  childAspectRatio: 3,
  ),
  children: [
  ListTile(
  title: const Text('القراء'),
  trailing: IconButton(
  onPressed: () {
  Navigator.of(context).push(MaterialPageRoute(
  builder: (builder) => Directionality(
  textDirection: TextDirection.rtl,
  child: ReaderPage(
  audioPlayer: _audioPlayer,
  appState: appState,
  listOfReciter: _recitersFuture,
  ))));
  },
  icon: Icon(CupertinoIcons.back,
  textDirection: TextDirection.ltr)),
  subtitle: SizedBox(
  height: 100,
  child: FutureBuilder<List<Reciter>>(
  future: _recitersFuture,
  builder: (context, snapshot) {
  if (snapshot.connectionState == ConnectionState.waiting) {
  return const Center(child: CircularProgressIndicator());
  } else if (snapshot.hasError) {
  return _buildErrorWidget();
  } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
  return _buildEmptyWidget();
  } else {
  return _buildRecitersList(snapshot.data!, appState);
  }
  },
  ),
  ),
  ),
  ListTile(
  title: Text('الراديو'),
  trailing: IconButton(
  onPressed: () {
  Navigator.of(context).push(MaterialPageRoute(
  builder: (builder) => Directionality(
  textDirection: TextDirection.rtl,
  child: RadioPage(
  audioPlayer: _audioPlayer,
  appState: appState,
  listOfRadio: _radioStationsFuture,
  ))));
  },
  icon: Icon(CupertinoIcons.back,
  textDirection: TextDirection.ltr)),
  subtitle: SizedBox(
  height: 100,
  child: FutureBuilder<List<RadioStation>>(
  future: _radioStationsFuture,
  builder: (context, snapshot) {
  if (snapshot.connectionState == ConnectionState.waiting) {
  return const Center(child: CircularProgressIndicator());
  } else if (snapshot.hasError) {
  return _buildErrorWidget();
  } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
  return _buildEmptyWidget();
  } else {
  return _buildRadioList(snapshot.data!, appState);
  }
  },
  ),
  ),
  ),
  ],
  ),*/
  Widget _buildRadioList(List<RadioStation> radioStations, AppState appState) {
    return ListView.builder(
      scrollDirection: Axis.vertical,
      itemCount: radioStations.length,
      itemBuilder: (context, index) {
        final radioStation = radioStations[index];
        return SizedBox(
          width: 100,
          height: 100,
          child: GestureDetector(
            child: Card(
              elevation: 0,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    radioStation.url == appState.playModel.url
                        ? appState.isPlaying == 2
                              ? Icons.pause
                              : Icons.radio
                        : Icons.radio,
                  ),
                  Text(
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    radioStation.name.length > 20
                        ? radioStation.name.substring(0, 20) + "..."
                        : radioStation.name,
                  ),
                ],
              ),
            ),
            onTap: () {
              if (appState.playModel.url == radioStation.url &&
                  appState.isPlaying == 2) {
                _stopRadio(appState);
                appState.isPlayingChange(1);
                var ss = appState.playModel;
                ss.isPlaying = false;
                ss.isRadio = true;
                ss.name = radioStation.name;
                ss.url = radioStation.url;
                appState.selectRadioChange(ss);
              } else {
                var ss = appState.playModel;
                ss.isPlaying = true;
                ss.isRadio = true;
                ss.name = radioStation.name;
                ss.url = radioStation.url;
                appState.selectRadioChange(ss);
                appState.isPlayingChange(2);

                _playRadio(radioStation.url, appState);
              }
            },
          ),
        );
      },
    );
  }

  Widget _buildErrorWidget() {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error, size: 60),
            const SizedBox(height: 16),
            Text(
              'حدث خطأ أثناء تحميل البيانات',
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.error,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'يرجى التحقق من اتصالك بالإنترنت أو ملف البيانات والمحاولة مرة أخرى.',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
              onPressed: () {
                setState(() {
                  _recitersFuture = fetchRecitersData();
                  _radioStationsFuture =
                      fetchRadioData() as Future<List<RadioStation>>;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyWidget() {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'لا يوجد قراء متاحون حالياً',
        style: theme.textTheme.titleMedium,
      ),
    );
  }

  Widget _buildRecitersList(List<Reciter> reciters, AppState appState) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 120,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: reciters.length,
        itemBuilder: (contextt, index) {
          final reciter = reciters[index];
          return GestureDetector(
            onTap: () {
              if (reciter.moshafList.length > 1) {
                showDialog(
                  context: context,
                  builder: (context) {
                    return AlertDialog(
                      title: Text("اختر المصحف"),
                      content: SizedBox(
                        width: double.maxFinite,
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: reciter.moshafList.length,
                          itemBuilder: (context, index) {
                            final moshaf = reciter.moshafList[index];
                            return ListTile(
                              title: Text(moshaf.name),
                              onTap: () {
                                Navigator.pop(context);
                                _openMoshafDetails(
                                  contextt,
                                  moshaf,
                                  reciter.name,
                                  appState,
                                );
                              },
                            );
                          },
                        ),
                      ),
                    );
                  },
                );
              } else {
                _openMoshafDetails(
                  context,
                  reciter.moshafList.first,
                  reciter.name,
                  appState,
                );
              }
            },
            child: ReciterCard(
              reciter: reciter,
              theme: theme,
              onMoshafTap: _openMoshafDetails,
            ),
          );
        },
      ),
    );
  }
}
