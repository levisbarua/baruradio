import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/station.dart';

class RemoteCatalogMeta {
  final int catalogVersion;
  final String updatedAt;
  final String syncedAt;
  final int remoteCount;

  const RemoteCatalogMeta({
    required this.catalogVersion,
    required this.updatedAt,
    required this.syncedAt,
    required this.remoteCount,
  });

  Map<String, dynamic> toJson() => {
        'catalogVersion': catalogVersion,
        'updatedAt': updatedAt,
        'syncedAt': syncedAt,
        'remoteCount': remoteCount,
      };

  factory RemoteCatalogMeta.fromJson(Map<String, dynamic> json) {
    return RemoteCatalogMeta(
      catalogVersion: (json['catalogVersion'] as num?)?.toInt() ?? 0,
      updatedAt: json['updatedAt'] as String? ?? '',
      syncedAt: json['syncedAt'] as String? ?? '',
      remoteCount: (json['remoteCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class StationService {
  static const String _favKey = 'pulse_radio_favorites';
  static const String _customKey = 'pulse_radio_custom';
  static const String _recentKey = 'pulse_radio_recent';
  static const String _lastKey = 'pulse_radio_last_station';
  static const String _remoteCatalogKey = 'baruradio_remote_catalog';
  static const String _remoteMetaKey = 'baruradio_remote_catalog_meta';

  static List<RadioStation> _effectiveCuratedCache = List.of(curatedStations);

  static const List<RadioStation> curatedStations = [
    // Verified Kenyan Radio Stations (40 live-tested stations)
    RadioStation(
      id: 'ke-classic-105',
      name: 'Classic 105 FM',
      genre: 'Pop / Classic Hits / Talk',
      country: 'Kenya',
      bitrate: '192 kbps',
      streamUrl: 'https://classic105-atunwadigital.streamguys1.com/classic105',
      homepage: 'https://classic105.com',
      assetLogo: 'assets/logos/ke-classic-105.png',
      description: 'Nairobi breakfast talk, classic hits, and contemporary pop.',
    ),
    RadioStation(
      id: 'ke-capital-fm',
      name: '98.4 Capital FM',
      genre: 'Pop / Urban / News',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://atunwadigital.streamguys1.com/capitalfm',
      homepage: 'https://www.capitalfm.co.ke',
      assetLogo: 'assets/logos/ke-capital-fm.png',
      description: 'Best mix of music, local news, and urban hits from Nairobi.',
    ),
    RadioStation(
      id: 'ke-kiss-100',
      name: 'Kiss 100 FM Kenya',
      genre: 'Urban / Hip Hop / Pop',
      country: 'Kenya',
      bitrate: '64 kbps',
      streamUrl: 'https://atunwadigital.streamguys1.com/kiss100fm',
      homepage: 'https://kiss100.co.ke',
      assetLogo: 'assets/logos/ke-kiss-100.png',
      description: 'Nairobi urban hits, hip hop, R&B, Afrobeats, and morning drive.',
    ),
    RadioStation(
      id: 'ke-nrg-radio',
      name: 'NRG Radio 97.1',
      genre: 'Urban / EDM / Hits',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://uksouth.streaming.broadcast.radio/nrg',
      homepage: 'https://nrg.radio',
      assetLogo: 'assets/logos/ke-nrg-radio.png',
      description: 'Kenya youth culture, chart hits, Afrobeats, EDM, and energetic DJs.',
    ),
    RadioStation(
      id: 'ke-homeboyz',
      name: 'Homeboyz Radio 103.5',
      genre: 'Urban / Hip Hop / Sports',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://homeboyzradio-atunwadigital.streamguys1.com/homeboyzradio',
      homepage: 'https://www.hbr.co.ke',
      assetLogo: 'assets/logos/ke-homeboyz.png',
      description: 'Home of urban music, hip hop, R&B, and Nairobi sports talk.',
    ),
    RadioStation(
      id: 'ke-smooth-fm',
      name: 'Smooth FM 105.5',
      genre: 'Soul / R&B / Smooth',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://xfm-atunwadigital.streamguys1.com/xfm',
      assetLogo: 'assets/logos/ke-smooth-fm.png',
      description: 'Relaxing R&B, soul classics, and smooth contemporary hits.',
    ),
    RadioStation(
      id: 'ke-radio-citizen',
      name: 'Radio Citizen',
      genre: 'Swahili / News / Talk',
      country: 'Kenya',
      bitrate: '130 kbps',
      streamUrl: 'https://radiocitizen-atunwadigital.streamguys1.com/radiocitizen/playlist.m3u8',
      homepage: 'https://www.citizen.digital',
      favicon: 'https://www.citizen.digital/apple-touch-icon.png',
      assetLogo: 'assets/logos/ke-radio-citizen.png',
      description: 'Kenya nationwide Swahili news, talk, sports, and local music.',
    ),
    RadioStation(
      id: 'ke-radio-maisha',
      name: 'Radio Maisha',
      genre: 'Swahili / News / Music',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://radiomaisha-atunwadigital.streamguys1.com/radiomaisha',
      assetLogo: 'assets/logos/ke-radio-maisha.png',
      description: 'Standard Group flagship Swahili news, talk, and East African hits.',
    ),
    RadioStation(
      id: 'ke-milele-fm',
      name: 'Milele FM',
      genre: 'Swahili / Music / Talk',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://milelefm-atunwadigital.streamguys1.com/milelefm',
      assetLogo: 'assets/logos/ke-milele-fm.png',
      description: 'Nationwide Swahili hits, Rhumba, gospel, and lively morning shows.',
    ),
    RadioStation(
      id: 'ke-hot-96',
      name: 'Hot 96 FM',
      genre: 'Urban / Pop / Talk',
      country: 'Kenya',
      bitrate: '64 kbps',
      streamUrl: 'https://hot96-atunwadigital.streamguys1.com/hot96',
      assetLogo: 'assets/logos/ke-hot-96.png',
      description: 'Royal Media Services urban English talk, hip-hop, and R&B.',
    ),
    RadioStation(
      id: 'ke-radio-47',
      name: 'Radio 47',
      genre: 'Swahili / News / Talk',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://streaming.shoutcast.com/radio-47?ver=690109',
      assetLogo: 'assets/logos/ke-radio-47.png',
      description: 'Cape Media nationwide Swahili news, sports, and current affairs.',
    ),
    RadioStation(
      id: 'ke-kameme-fm',
      name: 'Kameme FM',
      genre: 'Vernacular / News / Music',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://kamemefm-atunwadigital.streamguys1.com/kamemefm',
      favicon: 'https://cdn.radiosphere.io/images/f6b2a79d-b842-40f7-993a-d0ec902b156f_1720863384.webp.90?type=medium&blocking=false',
      assetLogo: 'assets/logos/ke-kameme-fm.png',
      description: 'Leading Kikuyu radio station for news, culture, and music.',
    ),
    RadioStation(
      id: 'ke-radio-jambo',
      name: 'Radio Jambo',
      genre: 'Swahili / Sports / Talk',
      country: 'Kenya',
      bitrate: '64 kbps',
      streamUrl: 'https://radiojambo-atunwadigital.streamguys1.com/radiojambo',
      homepage: 'https://radiojambo.co.ke',
      favicon: 'https://www.radiojambo.co.ke/assets/img/logo.webp',
      assetLogo: 'assets/logos/ke-radio-jambo.png',
      description: 'Swahili talk, Patanisho, sports updates, and East African hits.',
    ),
    RadioStation(
      id: 'ke-inooro-fm',
      name: 'Inooro FM',
      genre: 'Vernacular / News / Talk',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://inoorofm-atunwadigital.streamguys1.com/inoorofm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-inooro-fm.png',
      description: 'Royal Media Services Kikuyu news, talk, and Mugithi hits.',
    ),
    RadioStation(
      id: 'ke-ramogi-fm',
      name: 'Ramogi FM',
      genre: 'Vernacular / News / Talk',
      country: 'Kenya',
      bitrate: '130 kbps',
      streamUrl: 'https://ramogifm-atunwadigital.streamguys1.com/ramogifm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-ramogi-fm.png',
      description: 'Dholuo news, community talk, Rhumba, and Ohangla music.',
    ),
    RadioStation(
      id: 'ke-egesa-fm',
      name: 'Egesa FM',
      genre: 'Vernacular / Kisii / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://egesafm-atunwadigital.streamguys1.com/egesafm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-egesa-fm.png',
      description: 'Ekegusii broadcasting for news, community talk, and local music.',
    ),
    RadioStation(
      id: 'ke-musyi-fm',
      name: 'Musyi FM',
      genre: 'Vernacular / Kamba / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://musyifm-atunwadigital.streamguys1.com/musyifm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-musyi-fm.png',
      description: 'Kikamba news, Benga music, and Eastern Kenya community talk.',
    ),
    RadioStation(
      id: 'ke-mulembe-fm',
      name: 'Mulembe FM',
      genre: 'Vernacular / Luhya / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://mulembefm-atunwadigital.streamguys1.com/mulembefm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-mulembe-fm.png',
      description: 'Luhya broadcasting for news, culture, and Western Kenya hits.',
    ),
    RadioStation(
      id: 'ke-bahari-fm',
      name: 'Bahari FM',
      genre: 'Coastal / Swahili / Talk',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://baharifm-atunwadigital.streamguys1.com/baharifm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-bahari-fm.png',
      description: 'Swahili coastal broadcasting covering Mombasa and Coast region.',
    ),
    RadioStation(
      id: 'ke-chamgei-fm',
      name: 'Chamgei FM',
      genre: 'Vernacular / Kalenjin / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://chamgeifm-atunwadigital.streamguys1.com/chamgeifm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-chamgei-fm.png',
      description: 'Kalenjin news, Rift Valley talk, gospel, and regional hits.',
    ),
    RadioStation(
      id: 'ke-sulwe-fm',
      name: 'Sulwe FM',
      genre: 'Vernacular / Bukusu / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://sulwefm-atunwadigital.streamguys1.com/sulwefm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-sulwe-fm.png',
      description: 'Lubukusu news, culture, and Bungoma/Trans-Nzoia programming.',
    ),
    RadioStation(
      id: 'ke-muuga-fm',
      name: 'Muuga FM',
      genre: 'Vernacular / Meru / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://muugafm-atunwadigital.streamguys1.com/muugafm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-muuga-fm.png',
      description: 'Kimeru news, talk, and Mt. Kenya East music selection.',
    ),
    RadioStation(
      id: 'ke-wimwaro-fm',
      name: 'Wimwaro FM',
      genre: 'Vernacular / Embu / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://wimwarofm-atunwadigital.streamguys1.com/wimwarofm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-wimwaro-fm.png',
      description: 'Kiembu news, local culture, and community talk.',
    ),
    RadioStation(
      id: 'ke-vuuka-fm',
      name: 'Vuuka FM',
      genre: 'Vernacular / Maragoli / News',
      country: 'Kenya',
      bitrate: '66 kbps',
      streamUrl: 'https://vuukafm-atunwadigital.streamguys1.com/vuukafm/playlist.m3u8',
      assetLogo: 'assets/logos/ke-vuuka-fm.png',
      description: 'Maragoli news, Vihiga community talk, and gospel hits.',
    ),
    RadioStation(
      id: 'ke-gukena-fm',
      name: 'Gukena FM',
      genre: 'Vernacular / Kikuyu / Music',
      country: 'Kenya',
      bitrate: '64 kbps',
      streamUrl: 'https://gukenafm-atunwadigital.streamguys1.com/gukenafm',
      assetLogo: 'assets/logos/ke-gukena-fm.png',
      description: 'Radio Africa Group Kikuyu entertainment and Mugithi music.',
    ),
    RadioStation(
      id: 'ke-nation-fm',
      name: 'Nation FM 96.3',
      genre: 'News / Pop / Hits',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'http://stream.radiojar.com/3by7s8eg65quv',
      homepage: 'https://nation.africa',
      assetLogo: 'assets/logos/ke-nation-fm.png',
      description: 'Nation Media Group station: breaking Kenyan news and hits.',
    ),
    RadioStation(
      id: 'ke-ghetto-radio',
      name: 'Ghetto Radio 89.5',
      genre: 'Urban / Reggae / Sheng',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'http://stream.zeno.fm/cs4q33arb2zuv',
      favicon: 'https://i0.wp.com/ghettoradio.co.ke/wp-content/uploads/2024/09/ghetto-radio-favicon.png?fit=192%2C192&ssl=1',
      assetLogo: 'assets/logos/ke-ghetto-radio.png',
      description: 'Official Sheng station: reggae, dancehall, gengetone, and street talk.',
    ),
    RadioStation(
      id: 'ke-kbc',
      name: 'KBC Radio Kenya',
      genre: 'News / Swahili / Talk',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'http://stream.zeno.fm/ud2u96xst5quv',
      assetLogo: 'assets/logos/ke-kbc.png',
      description: 'Kenya Broadcasting Corporation national news and cultural programming.',
    ),
    RadioStation(
      id: 'ke-mayian-fm',
      name: 'Mayian FM',
      genre: 'Vernacular / Gospel / News',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://mayianfm-atunwadigital.streamguys1.com/mayianfm',
      assetLogo: 'assets/logos/ke-mayian-fm.png',
      description: 'Maasai community radio for news, music, and gospel.',
    ),
    RadioStation(
      id: 'ke-east-fm',
      name: 'East FM 106.3',
      genre: 'Asian / Pop / Hits',
      country: 'Kenya',
      bitrate: '64 kbps',
      streamUrl: 'https://eastfm-atunwadigital.streamguys1.com/eastfm',
      assetLogo: 'assets/logos/ke-east-fm.png',
      description: 'Nairobi Asian radio station playing Bollywood, Bhangra, and hits.',
    ),
    RadioStation(
      id: 'ke-radio-kaya',
      name: 'Radio Kaya 93.1',
      genre: 'Coastal / Swahili / Taarab',
      country: 'Kenya',
      bitrate: '112 kbps',
      streamUrl: 'http://usa9-vn.mixstream.net:8084/;',
      assetLogo: 'assets/logos/ke-radio-kaya.png',
      description: 'Kenyan Coast news, local talk, Bongo, and Taarab music.',
    ),
    RadioStation(
      id: 'ke-taach-fm',
      name: 'Taach FM',
      genre: 'Vernacular / News / Gospel',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://pegasus.nucast.co.uk:8064/stream',
      favicon: 'https://taachfm.co.ke/wp-content/uploads/2021/02/cropped-c1-2.jpg',
      assetLogo: 'assets/logos/ke-taach-fm.png',
      description: 'Rift Valley news, Kalenjin music, gospel, and community talk.',
    ),
    RadioStation(
      id: 'ke-kass-fm',
      name: 'Kass FM 89.1',
      genre: 'Vernacular / News / Talk',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://stream.zeno.fm/enb5xnu1qzzuv',
      homepage: 'https://kassfm.co.ke',
      assetLogo: 'assets/logos/ke-kass-fm.png',
      description: 'Premier Kalenjin news, morning talk, and Rift Valley culture.',
    ),
    RadioStation(
      id: 'ke-hope-fm',
      name: 'Hope FM 93.3',
      genre: 'Gospel / Worship / Talk',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://a5.asurahosting.com:7530/radio.mp3',
      homepage: 'https://hopemediakenya.org',
      assetLogo: 'assets/logos/ke-hope-fm.png',
      description: 'CITAM Christian contemporary music, inspiration, and family talk.',
    ),
    RadioStation(
      id: 'ke-waumini',
      name: 'Radio Waumini 88.3 FM',
      genre: 'Gospel / Faith / Talk',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'http://stream.zeno.fm/gvk894g072quv',
      assetLogo: 'assets/logos/ke-waumini.png',
      description: 'Catholic Radio Network of Kenya: gospel, reflections, and talk.',
    ),
    RadioStation(
      id: 'ke-radio-maria',
      name: 'Radio Maria Kenya',
      genre: 'Gospel / Talk / Faith',
      country: 'Kenya',
      bitrate: '64 kbps',
      streamUrl: 'http://dreamsiteradiocp2.com:8092/',
      assetLogo: 'assets/logos/ke-radio-maria.png',
      description: 'Catholic spiritual programming, prayers, and gospel music.',
    ),
    RadioStation(
      id: 'ke-jesus-is-lord',
      name: 'Jesus Is Lord Radio',
      genre: 'Gospel / Worship',
      country: 'Kenya',
      bitrate: '48 kbps',
      streamUrl: 'https://s3.radio.co/s97f38db97/listen',
      assetLogo: 'assets/logos/ke-jesus-is-lord.png',
      description: '24/7 Christian worship, sermons, and gospel programming.',
    ),
    RadioStation(
      id: 'ke-elixir',
      name: 'Elixir.fm Nairobi',
      genre: 'Electronic / Afro / Indie',
      country: 'Kenya',
      bitrate: '192 kbps',
      streamUrl: 'https://streaming.live365.com/a89962',
      assetLogo: 'assets/logos/ke-elixir.png',
      description: 'Nairobi curated underground electronic, Afrobeat, and indie.',
    ),
    RadioStation(
      id: 'ke-campus-radio',
      name: 'Campus Radio Kenya',
      genre: 'Urban / Youth / Hits',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://stream.zenolive.com/mayn36v1v8quv.aac',
      assetLogo: 'assets/logos/ke-campus-radio.png',
      description: 'University youth lifestyle, campus talk, and fresh Kenyan jams.',
    ),
    RadioStation(
      id: 'ke-jabulani-eldoret',
      name: 'Jabulani Radio Eldoret',
      genre: 'African Music / Urban',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://listen.radioking.com/radio/626272/stream/688567',
      assetLogo: 'assets/logos/ke-jabulani-eldoret.png',
      description: 'African hits and entertainment broadcasting from Eldoret.',
    ),
    RadioStation(
      id: 'ke-easy-fm',
      name: 'Easy FM 101.5',
      genre: 'Soul / R&B / Smooth',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://stream.zeno.fm/wvw02zaqpxquv',
      assetLogo: 'assets/logos/ke-easy-fm.png',
      description: 'Smooth soul, R&B, and easy listening from Kenya.',
    ),
    RadioStation(
      id: 'ke-flamingo',
      name: 'Flamingo Radio Nakuru',
      genre: 'Afro-Rhumba / Reggae / Gospel',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://stream.zeno.fm/215bpympks8uv',
      assetLogo: 'assets/logos/ke-flamingo.png',
      description: 'Nakuru streaming Afro-rhumba, reggae, dancehall, and hits.',
    ),
    RadioStation(
      id: 'ke-vof-sounds',
      name: 'VOF Sounds FM',
      genre: 'Swahili / Community / Music',
      country: 'Kenya',
      bitrate: '192 kbps',
      streamUrl: 'https://radio.secretoffuture.com/listen/vof_sounds_fm/radio.mp3',
      assetLogo: 'assets/logos/ke-vof-sounds.png',
      description: 'Kenyan community radio featuring Swahili talk and hits.',
    ),
    RadioStation(
      id: 'ke-emmachev',
      name: 'Emmachev Radio',
      genre: 'Urban / Indie',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://radio.emmachev.com/listen/emmachev-radio/radio.mp3',
      favicon: 'https://emmachev.com/wp-content/uploads/2022/07/Emmachev-Radio-Logo-1.jpg',
      assetLogo: 'assets/logos/ke-emmachev.png',
      description: 'Fresh Kenyan urban, indie, and Afro-fusion selection.',
    ),
    RadioStation(
      id: 'ke-generation-888',
      name: 'Radio Generation 88.8',
      genre: 'Pop / Hits / Youth',
      country: 'Kenya',
      bitrate: '128 kbps',
      streamUrl: 'https://stream-158.zeno.fm/f3wvbbqmdg8uv',
      assetLogo: 'assets/logos/ke-generation-888.png',
      description: 'Contemporary Kenyan youth hits and entertainment.',
    ),

    // International Curated Stations
    RadioStation(
      id: 'groove-salad',
      name: 'SomaFM: Groove Salad',
      genre: 'Ambient / Chillout',
      country: 'United States',
      bitrate: '128 kbps',
      streamUrl: 'https://ice1.somafm.com/groovesalad-128-mp3',
      homepage: 'https://somafm.com/groovesalad/',
      favicon: 'https://somafm.com/img3/groovesalad-400.jpg',
      assetLogo: 'assets/logos/groove-salad.png',
      description: 'A nicely chilled plate of ambient/downtempo beats and grooves.',
    ),
    RadioStation(
      id: 'nightwave-plaza',
      name: 'Nightwave Plaza',
      genre: 'Vaporwave / Synth',
      country: 'International',
      bitrate: '128 kbps',
      streamUrl: 'https://radio.plaza.one/mp3',
      homepage: 'https://plaza.one',
      assetLogo: 'assets/logos/nightwave-plaza.png',
      description: '24/7 online vaporwave and future funk radio station.',
    ),
    RadioStation(
      id: 'swiss-jazz',
      name: 'Radio Swiss Jazz',
      genre: 'Jazz & Blues',
      country: 'Switzerland',
      bitrate: '128 kbps',
      streamUrl: 'https://stream.srg-ssr.ch/m/rsj/mp3_128',
      homepage: 'https://www.radioswissjazz.ch',
      assetLogo: 'assets/logos/swiss-jazz.png',
      description: 'Smooth jazz, swing, bebop, and soul jazz round the clock.',
    ),
    RadioStation(
      id: 'swiss-classic',
      name: 'Radio Swiss Classic',
      genre: 'Classical',
      country: 'Switzerland',
      bitrate: '128 kbps',
      streamUrl: 'https://stream.srg-ssr.ch/m/rsc_de/mp3_128',
      homepage: 'https://www.radioswissclassic.ch',
      assetLogo: 'assets/logos/swiss-classic.png',
      description: 'Soothing classical masterpieces from baroque to romantic.',
    ),
    RadioStation(
      id: 'dance-wave',
      name: 'Dance Wave!',
      genre: 'Electronic / Dance',
      country: 'Hungary',
      bitrate: '128 kbps',
      streamUrl: 'https://dancewave.online/dance.mp3',
      homepage: 'https://dancewave.online',
      assetLogo: 'assets/logos/dance-wave.png',
      description: 'The hottest dance, club, house, and EDM hits non-stop.',
    ),
    RadioStation(
      id: 'kexp',
      name: 'KEXP 90.3 FM',
      genre: 'Indie / Alternative',
      country: 'United States',
      bitrate: '128 kbps',
      streamUrl: 'https://kexp-mp3-128.streamguys1.com/kexp128.mp3',
      homepage: 'https://kexp.org',
      favicon: 'https://www.kexp.org/static/assets/img/KEXP_ios_safari_152px.png',
      assetLogo: 'assets/logos/kexp.png',
      description: 'Where the music matters. Eclectic indie rock, folk, hip-hop, and world.',
    ),
    RadioStation(
      id: 'fip-radio',
      name: 'FIP (Radio France)',
      genre: 'Eclectic / World',
      country: 'France',
      bitrate: '128 kbps',
      streamUrl: 'https://icecast.radiofrance.fr/fip-midfi.mp3',
      homepage: 'https://www.radiofrance.fr/fip',
      assetLogo: 'assets/logos/fip-radio.png',
      description: 'Musical exploration without borders: jazz, world, rock, electro.',
    ),
    RadioStation(
      id: 'classic-fm',
      name: 'Classic FM UK',
      genre: 'Classical',
      country: 'United Kingdom',
      bitrate: '128 kbps',
      streamUrl: 'https://media-ssl.musicradio.com/ClassicFMMP3',
      homepage: 'https://www.classicfm.com',
      favicon: 'https://media-ssl.musicradio.com/favicon.ico',
      assetLogo: 'assets/logos/classic-fm.png',
      description: 'The worlds greatest classical music and cinema scores.',
    ),
    RadioStation(
      id: 'npr-program',
      name: 'NPR 24 Hour Stream',
      genre: 'News / Talk',
      country: 'United States',
      bitrate: '96 kbps',
      streamUrl: 'https://npr-ice.streamguys1.com/live.mp3',
      homepage: 'https://www.npr.org',
      assetLogo: 'assets/logos/npr-program.png',
      description: 'National Public Radio: breaking news, analysis, podcasts, and culture.',
    ),
  ];

  static RadioStation? findStationById(String id, [List<RadioStation>? extra]) {
    for (final s in _effectiveCuratedCache) {
      if (s.id == id) return s;
    }
    for (final s in curatedStations) {
      if (s.id == id) return s;
    }
    if (extra != null) {
      for (final s in extra) {
        if (s.id == id) return s;
      }
    }
    return null;
  }

  /// Merges [remote] station definitions onto [base] curated stations.
  /// - Remote entries with matching IDs update metadata/stream URLs while
  ///   preserving bundled `assetLogo` if remote leaves it empty.
  /// - New Kenyan remote stations are placed alongside Kenyan stations before
  ///   international curated stations.
  static List<RadioStation> mergeCatalogStations(
    List<RadioStation> base,
    List<RadioStation> remote, {
    List<String> deletedIds = const [],
  }) {
    final removed = deletedIds.toSet();
    final remoteById = <String, RadioStation>{
      for (final s in remote)
        if (s.id.trim().isNotEmpty && s.streamUrl.trim().isNotEmpty) s.id: s,
    };

    final mergedBase = <RadioStation>[];
    final seenIds = <String>{};

    for (final item in base) {
      if (removed.contains(item.id)) continue;
      seenIds.add(item.id);
      final override = remoteById[item.id];
      if (override != null) {
        mergedBase.add(
          RadioStation(
            id: item.id,
            name: override.name.isNotEmpty ? override.name : item.name,
            genre: override.genre.isNotEmpty ? override.genre : item.genre,
            country: override.country.isNotEmpty ? override.country : item.country,
            bitrate: override.bitrate.isNotEmpty ? override.bitrate : item.bitrate,
            streamUrl: override.streamUrl.isNotEmpty ? override.streamUrl : item.streamUrl,
            homepage: override.homepage.isNotEmpty ? override.homepage : item.homepage,
            favicon: override.favicon.isNotEmpty ? override.favicon : item.favicon,
            assetLogo: override.assetLogo.isNotEmpty ? override.assetLogo : item.assetLogo,
            description: override.description.isNotEmpty ? override.description : item.description,
          ),
        );
      } else {
        mergedBase.add(item);
      }
    }

    final extraKenyan = <RadioStation>[];
    final extraIntl = <RadioStation>[];
    for (final item in remote) {
      if (removed.contains(item.id) || seenIds.contains(item.id)) continue;
      if (item.streamUrl.trim().isEmpty) continue;
      seenIds.add(item.id);
      if (item.country.trim().toLowerCase() == 'kenya') {
        extraKenyan.add(item);
      } else {
        extraIntl.add(item);
      }
    }

    if (extraKenyan.isEmpty && extraIntl.isEmpty) {
      return mergedBase;
    }

    final firstIntlIdx = mergedBase.indexWhere(
      (s) => s.country.trim().toLowerCase() != 'kenya',
    );
    if (firstIntlIdx >= 0) {
      return [
        ...mergedBase.take(firstIntlIdx),
        ...extraKenyan,
        ...mergedBase.skip(firstIntlIdx),
        ...extraIntl,
      ];
    }
    return [...mergedBase, ...extraKenyan, ...extraIntl];
  }

  static Future<List<RadioStation>> loadEffectiveCuratedStations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_remoteCatalogKey);
      if (raw == null || raw.isEmpty) {
        _effectiveCuratedCache = List.of(curatedStations);
        return _effectiveCuratedCache;
      }
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final stationsJson = (decoded['stations'] as List? ?? const []);
      final remoteStations = stationsJson
          .map((e) => RadioStation.fromJson(e as Map<String, dynamic>))
          .toList();
      final deletedIds = (decoded['deletedIds'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();
      _effectiveCuratedCache = mergeCatalogStations(
        curatedStations,
        remoteStations,
        deletedIds: deletedIds,
      );
      return _effectiveCuratedCache;
    } catch (_) {
      _effectiveCuratedCache = List.of(curatedStations);
      return _effectiveCuratedCache;
    }
  }

  static Future<List<RadioStation>> saveRemoteCatalog({
    required List<RadioStation> stations,
    List<String> deletedIds = const [],
    int catalogVersion = 0,
    String updatedAt = '',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'stations': stations.map((s) => s.toJson()).toList(),
        'deletedIds': deletedIds,
      };
      await prefs.setString(_remoteCatalogKey, jsonEncode(payload));
      final meta = RemoteCatalogMeta(
        catalogVersion: catalogVersion,
        updatedAt: updatedAt,
        syncedAt: DateTime.now().toIso8601String(),
        remoteCount: stations.length,
      );
      await prefs.setString(_remoteMetaKey, jsonEncode(meta.toJson()));
    } catch (_) {}

    _effectiveCuratedCache = mergeCatalogStations(
      curatedStations,
      stations,
      deletedIds: deletedIds,
    );
    return _effectiveCuratedCache;
  }

  static Future<RemoteCatalogMeta?> loadRemoteCatalogMeta() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_remoteMetaKey);
      if (raw == null || raw.isEmpty) return null;
      return RemoteCatalogMeta.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static List<RadioStation> _parseStationList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    final curatedMap = {for (final s in curatedStations) s.id: s};
    return list.map((item) {
      final parsed = RadioStation.fromJson(item as Map<String, dynamic>);
      if (parsed.assetLogo.isEmpty && curatedMap.containsKey(parsed.id)) {
        return RadioStation(
          id: parsed.id,
          name: parsed.name,
          genre: parsed.genre,
          country: parsed.country,
          bitrate: parsed.bitrate,
          streamUrl: parsed.streamUrl,
          homepage: parsed.homepage,
          favicon: parsed.favicon,
          assetLogo: curatedMap[parsed.id]!.assetLogo,
          description: parsed.description,
        );
      }
      return parsed;
    }).toList();
  }

  static Future<List<RadioStation>> loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _parseStationList(prefs.getString(_favKey));
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveFavorites(List<RadioStation> favorites) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_favKey, jsonEncode(favorites.map((s) => s.toJson()).toList()));
    } catch (_) {}
  }

  static Future<List<RadioStation>> loadCustomStations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _parseStationList(prefs.getString(_customKey));
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCustomStations(List<RadioStation> customStations) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_customKey, jsonEncode(customStations.map((s) => s.toJson()).toList()));
    } catch (_) {}
  }

  static Future<List<RadioStation>> loadRecentStations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _parseStationList(prefs.getString(_recentKey));
    } catch (_) {
      return [];
    }
  }

  static Future<List<RadioStation>> addRecentStation(RadioStation station) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = _parseStationList(prefs.getString(_recentKey));
      existing.removeWhere((s) => s.id == station.id);
      existing.insert(0, station);
      final trimmed = existing.take(12).toList();
      await prefs.setString(_recentKey, jsonEncode(trimmed.map((s) => s.toJson()).toList()));
      await prefs.setString(_lastKey, jsonEncode(station.toJson()));
      return trimmed;
    } catch (_) {
      return [];
    }
  }

  static Future<RadioStation?> loadLastStation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_lastKey);
      if (raw == null || raw.isEmpty) return null;
      final parsed = RadioStation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final curated = findStationById(parsed.id);
      return curated ?? parsed;
    } catch (_) {
      return null;
    }
  }

  static Future<List<RadioStation>> searchGlobalStations({
    String query = '',
    String tag = '',
    String countryCode = '',
  }) async {
    final mirrors = [
      'https://de1.api.radio-browser.info',
      'https://fi1.api.radio-browser.info',
      'https://at1.api.radio-browser.info',
      'https://nl1.api.radio-browser.info',
    ];

    for (final host in mirrors) {
      try {
        final queryParams = <String, String>{
          'limit': '50',
          'hidebroken': 'true',
          'order': 'clickcount',
          'reverse': 'true',
        };
        if (query.trim().isNotEmpty) queryParams['name'] = query.trim();
        if (tag.trim().isNotEmpty) queryParams['tag'] = tag.trim();
        if (countryCode.trim().isNotEmpty) queryParams['countrycode'] = countryCode.trim();

        final uri = Uri.parse('$host/json/stations/search').replace(queryParameters: queryParams);
        final response = await http.get(uri).timeout(const Duration(seconds: 6));

        if (response.statusCode == 200) {
          final list = jsonDecode(response.body) as List;
          return list
              .map((item) => RadioStation.fromRadioBrowser(item as Map<String, dynamic>))
              .where((s) => s.streamUrl.isNotEmpty)
              .toList();
        }
      } catch (_) {
        // Continue to fallback mirror
      }
    }
    return [];
  }
}
