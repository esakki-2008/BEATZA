# BEATZA — Feel Every Beat.

BEATZA is an offline-first music app concept built with Flutter. The goal is to make music discovery and personal music libraries feel simple, fast, and reliable—even when a listener has no internet connection.

> Current status: early UI foundation. The screens currently use illustrative demo content; streaming, licensed catalogue access, downloads, and background playback are not implemented yet.

## Product direction

- Dark Premium visual identity with purple and cyan accents.
- Music discovery across languages, with an initial focus on Tamil music.
- Personal library for liked songs, playlists, recent listening, and downloads.
- Offline-first playback for audio files users are legally entitled to store and play.
- A future free/premium model is being explored; pricing and download limits are not implemented.

## Tech stack

- Flutter and Dart
- Material 3
- Google Fonts
- just_audio (planned audio playback integration)
- audio_service (planned background playback integration)
- shared_preferences (planned local preferences)
- permission_handler (planned permission handling)

## Current UI milestone

The first interface foundation includes:

- BEATZA branding and tagline.
- Dark Premium theme.
- Home, Search, and Library navigation.
- Language category chips.
- Featured mix and mood cards.
- Illustrative Tamil music rows.
- Mini-player preview control.

The current play controls are UI demonstrations only and do not play actual tracks.

## Getting started

Requirements: Flutter SDK compatible with the Dart constraint in `pubspec.yaml`.

From the project directory:

```powershell
flutter pub get
flutter analyze
```

To run on a configured device:

```powershell
flutter run
```

Android builds can also be produced using a configured cloud CI runner; a local Android SDK is not required for editing the Flutter source.

## Project structure

```text
lib/
  main.dart
  core/
    constants/
    theme/
  features/
    home/
    library/
    onboarding/
    player/
    search/
assets/
  icons/
  images/
```

## Copyright and music rights

BEATZA will only distribute or make downloadable music when the required licences and permissions are in place. Users may be able to import and play compatible local audio files they are legally entitled to use. The project does not bypass DRM or provide unauthorized copies of copyrighted recordings.

## Roadmap

1. Establish the responsive app shell and visual system.
2. Build onboarding and music preference selection.
3. Implement local audio discovery and playback.
4. Add playlists, favourites, and playback history.
5. Add offline download management for legally licensed or user-owned audio.
6. Add background playback, lock-screen controls, and cloud build/testing workflows.
7. Evaluate monetization after validating the product with users.

## Development

The repository's default branch is `main`. Changes are delivered in small milestones so they can be reviewed and pulled locally.
