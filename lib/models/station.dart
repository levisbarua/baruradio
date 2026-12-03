class RadioStation {
  final String id;
  final String name;
  final String genre;
  final String country;
  final String bitrate;
  final String streamUrl;
  final String homepage;
  final String favicon;
  final String assetLogo;
  final String description;

  const RadioStation({
    required this.id,
    required this.name,
    required this.genre,
    required this.country,
    required this.bitrate,
    required this.streamUrl,
    this.homepage = '',
    this.favicon = '',
    this.assetLogo = '',
    this.description = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'genre': genre,
        'country': country,
        'bitrate': bitrate,
        'streamUrl': streamUrl,
        'homepage': homepage,
        'favicon': favicon,
        'assetLogo': assetLogo,
        'description': description,
      };

  factory RadioStation.fromJson(Map<String, dynamic> json) {
    return RadioStation(
      id: json['id'] as String? ?? 'unknown-${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Unnamed Station',
      genre: json['genre'] as String? ?? 'Music',
      country: json['country'] as String? ?? 'Global',
      bitrate: json['bitrate'] as String? ?? 'Live',
      streamUrl: json['streamUrl'] as String? ?? '',
      homepage: json['homepage'] as String? ?? '',
      favicon: json['favicon'] as String? ?? '',
      assetLogo: json['assetLogo'] as String? ?? '',
      description: json['description'] as String? ?? '',
    );
  }

  factory RadioStation.fromRadioBrowser(Map<String, dynamic> item) {
    final tags = (item['tags'] as String? ?? '')
        .split(',')
        .where((s) => s.trim().isNotEmpty)
        .take(2)
        .join(' / ');
    final bitrateInt = item['bitrate'] as int? ?? 0;

    final rawFav = ((item['favicon'] ?? '') as String).trim();
    final validFav = rawFav.isNotEmpty &&
            rawFav.toLowerCase() != 'null' &&
            (rawFav.startsWith('http://') || rawFav.startsWith('https://')) &&
            !rawFav.toLowerCase().endsWith('.svg')
        ? rawFav
        : '';

    return RadioStation(
      id: 'rb-${item['stationuuid'] ?? DateTime.now().millisecondsSinceEpoch}',
      name: (item['name'] as String? ?? 'Online Station').trim(),
      genre: tags.isNotEmpty ? tags : 'Global Radio',
      country: (item['country'] as String? ?? 'International').trim(),
      bitrate: bitrateInt > 0 ? '$bitrateInt kbps' : 'Live',
      streamUrl: (item['url_resolved'] ?? item['url'] ?? '') as String,
      homepage: (item['homepage'] ?? '') as String,
      favicon: validFav,
      description: item['state'] != null && (item['state'] as String).isNotEmpty
          ? '${item['state']}, ${item['country']}'
          : (item['country'] as String? ?? ''),
    );
  }
}
