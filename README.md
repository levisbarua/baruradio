# Baruradio - Android Radio App

An Android internet radio app built with Flutter, Dart, `just_audio`, and `just_audio_background` in a Black, White, Electric Blue & Studio Gold theme.

## Features

- **40 Live-Verified Kenyan Stations + Global Curated List**: Classic 105 FM, 98.4 Capital FM, Kiss 100 FM, Radio Citizen, Radio Maisha, Milele FM, Hot 96 FM, Radio 47, Kameme FM, Radio Jambo, Inooro FM, Ramogi FM, Egesa FM, Musyi FM, Mulembe FM, Bahari FM, Chamgei FM, Sulwe FM, Muuga FM, Wimwaro FM, Vuuka FM, Gukena FM, Nation FM 96.3, Ghetto Radio 89.5, KBC Radio Kenya, Mayian FM, East FM 106.3, Radio Kaya 93.1, Taach FM, Radio Waumini, Radio Maria Kenya, Jesus Is Lord Radio, Elixir.fm, Campus Radio Kenya, and more—each with bundled station logos.
- **Worldwide Radio Browser Search**: Search 30,000+ live stations worldwide with quick country filters (Kenya, Uganda, Tanzania, Nigeria, South Africa, UK, USA, All World) and uniform broadcast badges.
- **Background Playback & Auto-Reconnect**: Protected Android `mediaPlayback` foreground service, lock-screen media controls, audio interruption handling, and automatic stream reconnect.
- **Live ICY Metadata**: Displays live song/artist/show titles when broadcast by the stream.
- **Live Broadcast Recording & Offline Playback**: Tap `REC` to record direct MP3/AAC and HLS `.m3u8` broadcasts and play them offline from **Saved Recordings**.
- **Sleep Timer**: 5, 15, 30, 45, 60, and 90-minute countdown with `+5 Min` extend and smooth fade-out.
- **Audio Equalizer & Boost**: Presets (*Flat*, *Bass Boost*, *Voice / Talk*, *Pop / Club*, *Jazz*, *Night*), manual band sliders, and loudness boost.
- **Radio Wake-Up Alarm & Drive Mode**: Native Android `AlarmManager` wake-up alarm and an oversized-button Car / Drive Mode screen.
- **Recently Played & Persistent Favorites**: Automatically resumes your last station and saves favorites locally.

## Run or Build APK

- **Run on USB-connected phone**: Double-click `run_android.bat` or run `flutter run`.
- **Build Release APK**: Double-click `build_apk.bat` or run `flutter build apk --release`.
