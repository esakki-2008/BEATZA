# BEATZA — Feel Every Beat.

BEATZA is an offline-first personal music player built with Flutter. It is designed to make a listener's own music library simple to manage and enjoy, including when there is no internet connection.

> Current status: local audio import, private app-managed offline copies on native platforms, library persistence, in-app playback controls, search, likes, mini-player, shuffle/repeat controls, a full-screen player, storage usage reporting, managed-file cleanup, Android audio-service integration, and on-device MyMusic DNA preferences are implemented. Physical-device validation is still required.

## Product direction

- Dark Premium visual identity with purple and cyan accents.
- Music discovery across languages, with an initial focus on Tamil music.
- Personal library for liked songs, playlists, recent listening, and downloads.
- Offline-first playback for audio files users are legally entitled to store and play.
- A future free/premium model is being explored; pricing and download limits are not implemented.

## Tech stack

- Flutter and Dart
- Material 3 and Google Fonts
- just_audio for local audio playback
- file_picker for the system audio file picker
- shared_preferences for the imported library and likes

## Current milestone: Local music foundation

- Import one or multiple audio files using the device's system file picker.
- Copy imported audio into BEATZA's private app storage on native platforms so playback does not depend on the original file location.
- Persist the library and liked-song choices locally.
- Keep browser imports in browser-managed storage when running on web.
- Play and pause imported tracks.
- Skip to the next or previous imported track.
- Seek within the current track using the mini-player.
- Search imported tracks by filename.
- Like tracks and remove tracks from the BEATZA library.
- Display an empty state when no local music has been imported.
- View estimated music storage usage and each imported track's size.
- Remove a track and its BEATZA-managed offline copy without deleting the original imported file.

On native platforms, BEATZA copies imported audio into its private app storage. The Storage Manager reports the size of each managed track and can delete only files located inside BEATZA's managed music directory; the original imported file is not deleted. Browser imports remain in browser-managed storage, where displayed sizes are estimates and removing a track releases its saved library reference subject to browser storage behavior.

## Getting started

Requirements: Flutter SDK compatible with the Dart constraint in pubspec.yaml.

Run flutter pub get, flutter analyze, and flutter test from the project directory. Use flutter run on a configured device.

Android builds can be produced using a configured cloud CI runner; a local Android SDK is not required for editing Flutter source.

## Current limitations / next milestones

- Validate background playback, Android notification controls, and lock-screen controls on a physical Android device.
- Reliable metadata and artwork extraction.
- Playlist creation and recently played history persistence.
- Low-storage warnings and a more detailed device-wide storage overview.
- A dedicated media library/database and resilient handling of moved files.
- Offline download management only for music that is licensed for distribution or otherwise legally available to the user.

## Copyright and music rights

BEATZA does not provide unauthorized copies of copyrighted recordings or bypass DRM. Users import compatible local audio files they are legally entitled to play. Any future catalogue, streaming, or download feature must have the required rights and licences.

## Development

The repository's default branch is main. Changes are delivered in small milestones so they can be reviewed and pulled locally.
