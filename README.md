# BEATZA — Feel Every Beat.

BEATZA is an offline-first personal music player built with Flutter. It is designed to make a listener's own music library simple to manage and enjoy, including when there is no internet connection.

> Current status: local audio import, private app-managed offline copies on native platforms, library persistence, in-app playback controls, search, likes, mini-player, shuffle/repeat controls, a full-screen player, and Android audio-service integration are implemented. Physical-device validation is still required. Physical-device validation is still required.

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

On native platforms, BEATZA copies imported audio into its private app storage. Removing a track from the library currently removes its library entry, not the underlying managed file; a dedicated storage-cleanup screen is planned. Browser imports use browser-managed storage and remain subject to browser storage limits.

## Getting started

Requirements: Flutter SDK compatible with the Dart constraint in pubspec.yaml.

Run flutter pub get, flutter analyze, and flutter test from the project directory. Use flutter run on a configured device.

Android builds can be produced using a configured cloud CI runner; a local Android SDK is not required for editing Flutter source.

## Current limitations / next milestones

- Validate background playback, Android notification controls, and lock-screen controls on a physical Android device.
- Reliable metadata and artwork extraction.
- Playlist creation and recently played history persistence.
- Storage usage reporting, managed-file cleanup, and low-storage warnings.
- A dedicated media library/database and resilient handling of moved files.
- Offline download management only for music that is licensed for distribution or otherwise legally available to the user.

## Copyright and music rights

BEATZA does not provide unauthorized copies of copyrighted recordings or bypass DRM. Users import compatible local audio files they are legally entitled to play. Any future catalogue, streaming, or download feature must have the required rights and licences.

## Development

The repository's default branch is main. Changes are delivered in small milestones so they can be reviewed and pulled locally.
