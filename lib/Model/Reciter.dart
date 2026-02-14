

class Reciter {
  final String name;
  final List<Moshaf> moshafList;

  Reciter({required this.name, required this.moshafList});

  factory Reciter.fromJson(Map<String, dynamic> json) {
    var moshafFromJson = json['moshaf'] as List;
    List<Moshaf> moshafList =
    moshafFromJson.map((i) => Moshaf.fromJson(i)).toList();
    return Reciter(
      name: json['name'],
      moshafList: moshafList,
    );
  }
}

class Moshaf {
  final String serverUrl;
  final List<int> surahNumbers;
  final String name;

  Moshaf({required this.serverUrl, required this.surahNumbers, required this.name});

  factory Moshaf.fromJson(Map<String, dynamic> json) {
    List<String> surahList = json['surah_list'].split(',');
    return Moshaf(
      serverUrl: json['server'],
      surahNumbers: surahList.map(int.parse).toList(),
      name: json['name'],
    );
  }
}
