import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/beatza_audio_handler.dart';
import 'utils/file_exists_stub.dart' if (dart.library.io) 'utils/file_exists_io.dart' as file_check;
import 'utils/audio_storage_stub.dart' if (dart.library.io) 'utils/audio_storage_io.dart' as audio_storage;

const beatzaBackground = Color(0xFF090910);
const beatzaSurface = Color(0xFF151521);
const beatzaPurple = Color(0xFF9B5CFF);
const beatzaCyan = Color(0xFF35D9E8);

late final BeatzaAudioHandler beatzaAudioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  beatzaAudioHandler = await AudioService.init<BeatzaAudioHandler>(
    builder: BeatzaAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.esakkiraja.beatza.audio',
      androidNotificationChannelName: 'BEATZA music playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
  runApp(BeatzaApp(audioHandler: beatzaAudioHandler));
}

class BeatzaApp extends StatelessWidget {
  const BeatzaApp({super.key, this.audioHandler});
  final BeatzaAudioHandler? audioHandler;
  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      brightness: Brightness.dark, useMaterial3: true,
      scaffoldBackgroundColor: beatzaBackground,
      colorScheme: const ColorScheme.dark(primary: beatzaPurple, secondary: beatzaCyan, surface: beatzaSurface),
    );
    return MaterialApp(
      title: 'BEATZA', debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        textTheme: GoogleFonts.poppinsTextTheme(base.textTheme),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF101019),
          indicatorColor: beatzaPurple.withValues(alpha: 0.2),
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11, color: states.contains(WidgetState.selected) ? beatzaCyan : Colors.white54,
            fontWeight: FontWeight.w600,
          )),
        ),
      ),
      home: BeatzaShell(audioHandler: audioHandler),
    );
  }
}

class LocalTrack {
  const LocalTrack({required this.path, required this.title, this.artist = 'Local audio'});
  final String path;
  final String title;
  final String artist;
  Map<String, String> toJson() => {'path': path, 'title': title, 'artist': artist};
  factory LocalTrack.fromJson(Map<String, dynamic> json) => LocalTrack(
    path: json['path'] as String, title: json['title'] as String,
    artist: (json['artist'] as String?) ?? 'Local audio',
  );
}

class BeatzaShell extends StatefulWidget {
  const BeatzaShell({super.key, this.audioHandler});
  final BeatzaAudioHandler? audioHandler;
  @override
  State<BeatzaShell> createState() => _BeatzaShellState();
}

class _BeatzaShellState extends State<BeatzaShell> {
  int _tab = 0;
  int _category = 0;
  final _categories = const ['For You', 'Tamil', 'Hindi', 'Telugu', 'Malayalam'];
  final List<LocalTrack> _tracks = [];
  final Set<String> _likedPaths = {};
  final List<String> _recentPaths = [];
  AudioPlayer? _fallbackPlayer;
  AudioPlayer get _activePlayer => widget.audioHandler?.player ?? (_fallbackPlayer ??= AudioPlayer());
  AudioPlayer? get _player => widget.audioHandler?.player ?? _fallbackPlayer;
  StreamSubscription<MediaItem?>? _mediaItemSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  int? _currentIndex;
  bool _isPlaying = false;
  bool _isImporting = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _error;
  String _searchQuery = '';

  List<LocalTrack> get _filteredTracks => _tracks.where(
    (track) => '${track.title} ${track.artist}'.toLowerCase().contains(_searchQuery),
  ).toList();

  @override
  void initState() {
    super.initState();
    _loadLibrary();
    _mediaItemSubscription = widget.audioHandler?.mediaItem.listen((item) {
      if (!mounted || item == null) return;
      final index = _tracks.indexWhere((track) => track.path == item.id);
      if (index >= 0) setState(() => _currentIndex = index);
    });
  }

  Future<void> _loadLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList('beatza.localTracks') ?? [];
    final liked = prefs.getStringList('beatza.likedTracks') ?? [];
    final loadedTracks = <LocalTrack>[];
    for (final item in stored) {
      try {
        final track = LocalTrack.fromJson(jsonDecode(item) as Map<String, dynamic>);
        if (kIsWeb) {
          loadedTracks.add(track);
        } else if (file_check.localFileExists(track.path)) {
          // Migrate previously imported tracks into BEATZA's private offline folder.
          final offlinePath = await audio_storage.storeAudioFile(track.path, track.title);
          loadedTracks.add(LocalTrack(
            path: offlinePath ?? track.path,
            title: track.title,
            artist: track.artist,
          ));
        }
      } catch (error) {
        debugPrint('BEATZA library restore skipped a track: $error');
      }
    }
    if (!mounted) return;
    setState(() {
      _tracks.addAll(loadedTracks);
      for (final track in _tracks) {
        if (liked.contains(track.title)) _likedPaths.add(track.path);
      }
    });
    await _saveLibrary();
  }

  Future<void> _saveLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('beatza.localTracks', _tracks.map((e) => jsonEncode(e.toJson())).toList());
    final likedTitles = _tracks
        .where((track) => _likedPaths.contains(track.path))
        .map((track) => track.title)
        .toSet()
        .toList();
    await prefs.setStringList('beatza.likedTracks', likedTitles);
  }

  Future<void> _importAudio() async {
    if (_isImporting) return;
    setState(() { _isImporting = true; _error = null; });
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true, withData: kIsWeb);
      if (result == null) return;
      var added = 0;
      for (final file in result.files) {
        final name = file.name.replaceFirst(RegExp(r'\.[^.]+
      }
      await _saveLibrary();
      if (!mounted) return;
      setState(() {});
      _showMessage(added == 0 ? 'No new audio files were added.' : 'Added $added ${added == 1 ? 'track' : 'tracks'} to your library.');
    } catch (error) {
      if (mounted) {
        setState(() => _error = kIsWeb
            ? 'Could not save this audio in browser storage. Try a smaller audio file or free browser storage.'
            : 'Could not import audio: $error');
        _showMessage(_error!);
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    try {
      final player = _activePlayer;
      if (_currentIndex == index && player.playing) {
        await player.pause();
        if (mounted) setState(() => _isPlaying = false);
        return;
      }
      if (_currentIndex != index) {
        final handler = widget.audioHandler;
        if (handler != null) {
          await handler.setPlaylist(_tracks.map((track) => MediaItem(id: track.path, title: track.title, artist: track.artist)).toList());
          await handler.skipToQueueItem(index);
        } else {
          await _setTrackSource(player, _tracks[index].path);
        }
        _currentIndex = index;
        _position = Duration.zero;
        _duration = player.duration ?? Duration.zero;
      }
      _playerStateSubscription ??= player.playerStateStream.listen((state) {
        if (!mounted) return;
        setState(() {
          _isPlaying = state.playing;
          if (state.processingState == ProcessingState.completed) {
            _isPlaying = false;
            _position = _duration;
          }
        });
        if (state.processingState == ProcessingState.completed) _playNext();
      });
      _positionSubscription ??= player.positionStream.listen((position) {
        if (mounted) setState(() => _position = position);
      });
      _durationSubscription ??= player.durationStream.listen((duration) {
        if (duration != null && mounted) setState(() => _duration = duration);
      });
      _recentPaths.remove(_tracks[index].path);
      _recentPaths.insert(0, _tracks[index].path);
      if (_recentPaths.length > 30) _recentPaths.removeLast();
      unawaited(widget.audioHandler?.play() ?? player.play());
      if (mounted) setState(() => _isPlaying = true);
    } catch (error, stackTrace) {
      debugPrint('BEATZA playback error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        _showMessage('Playback failed: $error');
      }
    }
  }

  Future<void> _setTrackSource(AudioPlayer player, String source) async {
    if (source.startsWith('data:') || source.startsWith('http://') || source.startsWith('https://')) {
      await player.setAudioSource(AudioSource.uri(Uri.parse(source)));
    } else {
      await player.setFilePath(source);
    }
  }

  String _audioMimeType(String name) {
    final extension = name.split('.').last.toLowerCase();
    return switch (extension) {
      'mp3' => 'audio/mpeg',
      'wav' => 'audio/wav',
      'm4a' => 'audio/mp4',
      'aac' => 'audio/aac',
      'ogg' => 'audio/ogg',
      'flac' => 'audio/flac',
      'opus' => 'audio/opus',
      _ => 'application/octet-stream',
    };
  }

  Future<void> _playNext() async {
    if (_tracks.isEmpty) return;
    if (widget.audioHandler != null) { await widget.audioHandler!.skipToNext(); }
    else { await _playTrack(((_currentIndex ?? -1) + 1) % _tracks.length); }
  }
  Future<void> _playPrevious() async {
    if (_tracks.isEmpty) return;
    if (widget.audioHandler != null) { await widget.audioHandler!.skipToPrevious(); }
    else { await _playTrack(((_currentIndex ?? 0) - 1 + _tracks.length) % _tracks.length); }
  }

  Future<void> _toggleShuffle() async {
    final handler = widget.audioHandler;
    if (handler == null) {
      await _activePlayer.setShuffleModeEnabled(!_activePlayer.shuffleModeEnabled);
    } else {
      await handler.toggleShuffle();
    }
    if (mounted) setState(() {});
  }

  Future<void> _cycleRepeat() async {
    final handler = widget.audioHandler;
    if (handler == null) {
      final next = switch (_activePlayer.loopMode) {
        LoopMode.off => LoopMode.all,
        LoopMode.all => LoopMode.one,
        LoopMode.one => LoopMode.off,
      };
      await _activePlayer.setLoopMode(next);
    } else {
      await handler.cycleRepeatMode();
    }
    if (mounted) setState(() {});
  }

  String get _repeatLabel {
    final mode = widget.audioHandler?.repeatMode ?? switch (_activePlayer.loopMode) {
      LoopMode.all => AudioServiceRepeatMode.all,
      LoopMode.one => AudioServiceRepeatMode.one,
      _ => AudioServiceRepeatMode.none,
    };
    return switch (mode) {
      AudioServiceRepeatMode.all => 'Repeat all',
      AudioServiceRepeatMode.one => 'Repeat one',
      _ => 'Repeat off',
    };
  }

  Future<void> _openNowPlaying() async {
    if (_currentIndex == null || _currentIndex! >= _tracks.length) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _nowPlayingPage(),
    ));
  }

  Widget _nowPlayingPage() {
    final track = _tracks[_currentIndex!];
    final shuffle = widget.audioHandler?.shuffleEnabled ?? _activePlayer.shuffleModeEnabled;
    final repeat = _repeatLabel;
    return Scaffold(
      appBar: AppBar(title: const Text('NOW PLAYING'), centerTitle: true),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 20, 26, 28),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Container(width: 270, height: 270,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(34),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [beatzaPurple, Color(0xFF30204D), beatzaCyan]),
              boxShadow: [BoxShadow(color: beatzaPurple.withValues(alpha: 0.25), blurRadius: 40, spreadRadius: 4)]),
            child: const Icon(Icons.graphic_eq_rounded, size: 112, color: Colors.white)),
          Column(children: [
            Text(track.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text(track.artist, style: const TextStyle(color: Colors.white54)),
          ]),
          Column(children: [
            Slider(value: _duration.inMilliseconds <= 0 ? 0 : _position.inMilliseconds.clamp(0, _duration.inMilliseconds).toDouble(),
              max: _duration.inMilliseconds <= 0 ? 1 : _duration.inMilliseconds.toDouble(),
              onChanged: (value) => setState(() => _position = Duration(milliseconds: value.round())),
              onChangeEnd: (value) => _player?.seek(Duration(milliseconds: value.round()))),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(_formatDuration(_position), style: const TextStyle(fontSize: 11, color: Colors.white54)),
              Text(_formatDuration(_duration), style: const TextStyle(fontSize: 11, color: Colors.white54)),
            ]),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(tooltip: 'Shuffle', onPressed: _toggleShuffle,
              icon: Icon(Icons.shuffle_rounded, color: shuffle ? beatzaCyan : Colors.white54, size: 25)),
            IconButton(tooltip: 'Previous', onPressed: _playPrevious, icon: const Icon(Icons.skip_previous_rounded, size: 38)),
            Container(width: 68, height: 68, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [beatzaPurple, beatzaCyan])),
              child: IconButton(onPressed: () async {
                if (_isPlaying) { await (widget.audioHandler?.pause() ?? _activePlayer.pause()); }
                else { await (widget.audioHandler?.play() ?? _activePlayer.play()); }
                if (mounted) setState(() => _isPlaying = !_isPlaying);
              }, icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 36))),
            IconButton(tooltip: 'Next', onPressed: _playNext, icon: const Icon(Icons.skip_next_rounded, size: 38)),
            IconButton(tooltip: repeat, onPressed: _cycleRepeat,
              icon: Icon(Icons.repeat_rounded, color: repeat == 'Repeat off' ? Colors.white54 : beatzaCyan, size: 25)),
          ]),
          Text(repeat, style: const TextStyle(fontSize: 11, color: Colors.white54)),
        ]),
      )),
    );
  }

  String _formatDuration(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _toggleLike(LocalTrack track) async {
    setState(() {
      if (!_likedPaths.add(track.path)) _likedPaths.remove(track.path);
    });
    await _saveLibrary();
  }

  Future<void> _removeTrack(LocalTrack track) async {
    if (_currentIndex != null && _tracks[_currentIndex!].path == track.path) {
      await _player?.stop();
      _currentIndex = null;
      _isPlaying = false;
    }
    setState(() {
      _tracks.removeWhere((item) => item.path == track.path);
      _likedPaths.remove(track.path);
      _recentPaths.remove(track.path);
    });
    await _saveLibrary();
  }

  @override
  void dispose() {
    _playerStateSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _mediaItemSubscription?.cancel();
    _fallbackPlayer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_homePage(), _searchPage(), _libraryPage()];
    return Scaffold(
      body: SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_currentIndex != null && _currentIndex! < _tracks.length) _miniPlayer(),
        NavigationBar(
          height: 66, selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded, color: beatzaCyan), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
            NavigationDestination(icon: Icon(Icons.library_music_outlined), label: 'Library'),
          ],
        ),
      ]),
    );
  }

  Widget _homePage() => CustomScrollView(
    key: const PageStorageKey('beatza-home'),
    slivers: [SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      sliver: SliverList(delegate: SliverChildListDelegate([
        _brandHeader(), const SizedBox(height: 28),
        Text('YOUR MUSIC. YOUR WORLD.', style: TextStyle(color: beatzaCyan.withValues(alpha: 0.9), fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
        const SizedBox(height: 7),
        Text('Feel the rhythm.', style: GoogleFonts.poppins(fontSize: 27, fontWeight: FontWeight.w700)),
        Text('Your personal music, ready when you are.', style: TextStyle(color: Colors.white.withValues(alpha: 0.55))),
        const SizedBox(height: 20), _searchPrompt(), const SizedBox(height: 22),
        _categorySelector(), const SizedBox(height: 27),
        _sectionHeading('Your local music', 'Tracks stored on this device'), const SizedBox(height: 12),
        _importCard(), const SizedBox(height: 24),
        _sectionHeading('Made for your mood', 'Explore your sound'), const SizedBox(height: 14),
        _moodCards(), const SizedBox(height: 24),
        _sectionHeading('Your shortcuts', 'Pick up where you left off'), const SizedBox(height: 12),
        _shortcutCards(),
      ])),
    )],
  );

  Widget _brandHeader() => Row(children: [
    Container(height: 43, width: 43, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: const LinearGradient(colors: [beatzaPurple, beatzaCyan])), child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 27)),
    const SizedBox(width: 11),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('BEATZA', style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2)),
      Text('FEEL EVERY BEAT.', style: GoogleFonts.poppins(fontSize: 8, letterSpacing: 2, color: beatzaCyan, fontWeight: FontWeight.w600)),
    ]),
    const Spacer(),
    IconButton(tooltip: 'Import music', onPressed: _importAudio, icon: const Icon(Icons.add_rounded), style: IconButton.styleFrom(backgroundColor: beatzaSurface)),
  ]);

  Widget _searchPrompt() => InkWell(
    borderRadius: BorderRadius.circular(16), onTap: () => setState(() => _tab = 1),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: 0.06))),
      child: Row(children: [
        const Icon(Icons.search_rounded, color: beatzaCyan), const SizedBox(width: 11),
        Text('Search your imported music...', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12)),
      ]),
    ),
  );

  Widget _categorySelector() => SizedBox(height: 39, child: ListView.separated(
    scrollDirection: Axis.horizontal, itemCount: _categories.length,
    separatorBuilder: (_, __) => const SizedBox(width: 9),
    itemBuilder: (context, index) {
      final selected = _category == index;
      return ChoiceChip(
        label: Text(_categories[index]), selected: selected,
        onSelected: (_) => setState(() => _category = index), showCheckmark: false,
        selectedColor: beatzaPurple, backgroundColor: beatzaSurface,
        side: BorderSide(color: selected ? beatzaPurple : Colors.white.withValues(alpha: 0.07)),
        labelStyle: TextStyle(color: selected ? Colors.white : Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      );
    },
  ));

  Widget _sectionHeading(String title, String subtitle) => Row(children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      const SizedBox(height: 3),
      Text(subtitle, style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.45))),
    ])),
  ]);

  Widget _importCard() => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: beatzaPurple.withValues(alpha: 0.35))),
    child: Row(children: [
      Container(height: 48, width: 48, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: beatzaPurple.withValues(alpha: 0.18)), child: const Icon(Icons.library_music_rounded, color: beatzaCyan, size: 26)),
      const SizedBox(width: 13),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Bring your music', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text('${_tracks.length} tracks in your library', style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ])),
      FilledButton(
        onPressed: _isImporting ? null : _importAudio,
        style: FilledButton.styleFrom(backgroundColor: beatzaPurple, visualDensity: VisualDensity.compact),
        child: _isImporting ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Import'),
      ),
    ]),
  );

  Widget _moodCards() {
    final moods = [
      (title: 'Chill Vibes', icon: Icons.nightlight_round, color: const Color(0xFF49336F)),
      (title: 'Feel Good', icon: Icons.wb_sunny_rounded, color: const Color(0xFF74452D)),
      (title: 'Heart Touch', icon: Icons.favorite_rounded, color: const Color(0xFF71334C)),
    ];
    return SizedBox(height: 118, child: ListView.separated(
      scrollDirection: Axis.horizontal, itemCount: moods.length,
      separatorBuilder: (_, __) => const SizedBox(width: 11),
      itemBuilder: (context, index) {
        final mood = moods[index];
        return Container(width: 126, padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: mood.color, borderRadius: BorderRadius.circular(17)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Icon(mood.icon, color: Colors.white, size: 25),
            Text(mood.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        );
      },
    ));
  }

  Widget _trackTile(LocalTrack track, int index) {
    final current = _currentIndex == index;
    final liked = _likedPaths.contains(track.path);
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      tileColor: beatzaSurface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(height: 44, width: 44,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), gradient: const LinearGradient(colors: [Color(0xFF49316B), Color(0xFF17606B)])),
        child: Icon(current && _isPlaying ? Icons.equalizer_rounded : Icons.music_note_rounded, color: Colors.white)),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      subtitle: Text(track.artist, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: SizedBox(width: 88, child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        IconButton(tooltip: liked ? 'Unlike' : 'Like', visualDensity: VisualDensity.compact, onPressed: () => _toggleLike(track),
          icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: liked ? beatzaPurple : Colors.white54, size: 19)),
        IconButton(tooltip: 'Play', visualDensity: VisualDensity.compact, onPressed: () => _playTrack(index),
          icon: Icon(current && _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: beatzaCyan)),
      ])),
      onTap: () => _playTrack(index),
    ));
  }

  Widget _shortcutCards() => Row(children: [
    Expanded(child: _shortcut('Liked Songs', Icons.favorite_rounded, () => setState(() => _tab = 2))),
    const SizedBox(width: 11),
    Expanded(child: _shortcut('Your Library', Icons.library_music_rounded, () => setState(() => _tab = 2))),
  ]);

  Widget _shortcut(String title, IconData icon, VoidCallback onTap) => InkWell(
    borderRadius: BorderRadius.circular(15), onTap: onTap,
    child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: beatzaPurple, size: 24), const SizedBox(height: 11),
        Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      ])),
  );

  Widget _miniPlayer() {
    final track = _tracks[_currentIndex!];
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 0), padding: const EdgeInsets.fromLTRB(12, 8, 8, 7),
      decoration: BoxDecoration(color: const Color(0xFF20202D), borderRadius: const BorderRadius.vertical(top: Radius.circular(14)), border: Border.all(color: Colors.white.withValues(alpha: 0.07))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(height: 37, width: 37, decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), gradient: const LinearGradient(colors: [beatzaPurple, beatzaCyan])), child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 20)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
            Text(track.artist, style: const TextStyle(fontSize: 9, color: Colors.white54)),
          ])),
          IconButton(tooltip: 'Now playing', visualDensity: VisualDensity.compact, onPressed: _openNowPlaying, icon: const Icon(Icons.open_in_full_rounded, color: beatzaPurple)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: _playPrevious, icon: const Icon(Icons.skip_previous_rounded, color: Colors.white70)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () => _isPlaying ? (widget.audioHandler?.pause() ?? _activePlayer.pause()) : (widget.audioHandler?.play() ?? _activePlayer.play()),
            icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: beatzaCyan)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: _playNext, icon: const Icon(Icons.skip_next_rounded, color: Colors.white70)),
        ]),
        if (_duration.inMilliseconds > 0) SliderTheme(
          data: SliderTheme.of(context).copyWith(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4), overlayShape: SliderComponentShape.noOverlay),
          child: Slider(
            min: 0, max: _duration.inMilliseconds.toDouble(),
            value: _position.inMilliseconds.clamp(0, _duration.inMilliseconds).toDouble(),
            onChanged: (value) => setState(() => _position = Duration(milliseconds: value.round())),
            onChangeEnd: (value) => _player?.seek(Duration(milliseconds: value.round())),
          ),
        ),
      ]),
    );
  }

  Widget _searchPage() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Search', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
      const SizedBox(height: 7),
      Text('Find music you imported to this device.', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
      const SizedBox(height: 20),
      TextField(
        onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
        decoration: InputDecoration(hintText: 'Search your songs...', hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
          prefixIcon: const Icon(Icons.search_rounded, color: beatzaCyan), filled: true, fillColor: beatzaSurface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)),
      ),
      const SizedBox(height: 20),
      Expanded(child: _filteredTracks.isEmpty
        ? _emptyState(Icons.search_rounded, 'No matching tracks', 'Import audio files or try another search.')
        : ListView(children: [for (final track in _filteredTracks) _trackTile(track, _tracks.indexOf(track))])),
    ]),
  );

  Widget _emptyState(IconData icon, String title, String subtitle) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 42, color: beatzaPurple), const SizedBox(height: 12),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 5),
      Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ])),
  );

  Widget _libraryPage() {
    final liked = _tracks.where((track) => _likedPaths.contains(track.path)).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Your Library', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
        const SizedBox(height: 7),
        Text('Your music collection, all in one place.', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _libraryStat('All tracks', _tracks.length.toString(), Icons.library_music_rounded)),
          const SizedBox(width: 10),
          Expanded(child: _libraryStat('Liked', liked.length.toString(), Icons.favorite_rounded)),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          const Expanded(child: Text('All music', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          TextButton.icon(onPressed: _importAudio, icon: const Icon(Icons.add_rounded, size: 17), label: const Text('Import')),
        ]),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 11))),
        Expanded(child: _tracks.isEmpty
          ? _emptyState(Icons.headphones_rounded, 'Your library is waiting', 'Tap Import to add audio files stored on your device.')
          : ListView(children: [
              for (var i = 0; i < _tracks.length; i++)
                Dismissible(
                  key: ValueKey(_tracks[i].path), direction: DismissDirection.endToStart,
                  background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(color: Colors.redAccent.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent)),
                  onDismissed: (_) => _removeTrack(_tracks[i]),
                  child: _trackTile(_tracks[i], i),
                ),
            ])),
      ]),
    );
  }

  Widget _libraryStat(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Icon(icon, color: beatzaCyan, size: 20), const SizedBox(width: 9),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]),
  );

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }
}
), '');
        final title = name.isEmpty ? file.name : name;
        final path = kIsWeb
            ? (file.bytes == null ? null : Uri.dataFromBytes(file.bytes!, mimeType: _audioMimeType(file.name)).toString())
            : (file.path == null ? null : await audio_storage.storeAudioFile(file.path!, title));
        if (path == null || path.isEmpty || _tracks.any((track) => track.path == path)) continue;
        _tracks.add(LocalTrack(path: path, title: title));
        added++;
      }
      await _saveLibrary();
      if (!mounted) return;
      setState(() {});
      _showMessage(added == 0 ? 'No new audio files were added.' : 'Added $added ${added == 1 ? 'track' : 'tracks'} to your library.');
    } catch (error) {
      if (mounted) {
        setState(() => _error = kIsWeb
            ? 'Could not save this audio in browser storage. Try a smaller audio file or free browser storage.'
            : 'Could not import audio: $error');
        _showMessage(_error!);
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    try {
      final player = _activePlayer;
      if (_currentIndex == index && player.playing) {
        await player.pause();
        if (mounted) setState(() => _isPlaying = false);
        return;
      }
      if (_currentIndex != index) {
        final handler = widget.audioHandler;
        if (handler != null) {
          await handler.setPlaylist(_tracks.map((track) => MediaItem(id: track.path, title: track.title, artist: track.artist)).toList());
          await handler.skipToQueueItem(index);
        } else {
          await _setTrackSource(player, _tracks[index].path);
        }
        _currentIndex = index;
        _position = Duration.zero;
        _duration = player.duration ?? Duration.zero;
      }
      _playerStateSubscription ??= player.playerStateStream.listen((state) {
        if (!mounted) return;
        setState(() {
          _isPlaying = state.playing;
          if (state.processingState == ProcessingState.completed) {
            _isPlaying = false;
            _position = _duration;
          }
        });
        if (state.processingState == ProcessingState.completed) _playNext();
      });
      _positionSubscription ??= player.positionStream.listen((position) {
        if (mounted) setState(() => _position = position);
      });
      _durationSubscription ??= player.durationStream.listen((duration) {
        if (duration != null && mounted) setState(() => _duration = duration);
      });
      _recentPaths.remove(_tracks[index].path);
      _recentPaths.insert(0, _tracks[index].path);
      if (_recentPaths.length > 30) _recentPaths.removeLast();
      unawaited(widget.audioHandler?.play() ?? player.play());
      if (mounted) setState(() => _isPlaying = true);
    } catch (error, stackTrace) {
      debugPrint('BEATZA playback error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        _showMessage('Playback failed: $error');
      }
    }
  }

  Future<void> _setTrackSource(AudioPlayer player, String source) async {
    if (source.startsWith('data:') || source.startsWith('http://') || source.startsWith('https://')) {
      await player.setAudioSource(AudioSource.uri(Uri.parse(source)));
    } else {
      await player.setFilePath(source);
    }
  }

  String _audioMimeType(String name) {
    final extension = name.split('.').last.toLowerCase();
    return switch (extension) {
      'mp3' => 'audio/mpeg',
      'wav' => 'audio/wav',
      'm4a' => 'audio/mp4',
      'aac' => 'audio/aac',
      'ogg' => 'audio/ogg',
      'flac' => 'audio/flac',
      'opus' => 'audio/opus',
      _ => 'application/octet-stream',
    };
  }

  Future<void> _playNext() async {
    if (_tracks.isEmpty) return;
    if (widget.audioHandler != null) { await widget.audioHandler!.skipToNext(); }
    else { await _playTrack(((_currentIndex ?? -1) + 1) % _tracks.length); }
  }
  Future<void> _playPrevious() async {
    if (_tracks.isEmpty) return;
    if (widget.audioHandler != null) { await widget.audioHandler!.skipToPrevious(); }
    else { await _playTrack(((_currentIndex ?? 0) - 1 + _tracks.length) % _tracks.length); }
  }

  Future<void> _toggleShuffle() async {
    final handler = widget.audioHandler;
    if (handler == null) {
      await _activePlayer.setShuffleModeEnabled(!_activePlayer.shuffleModeEnabled);
    } else {
      await handler.toggleShuffle();
    }
    if (mounted) setState(() {});
  }

  Future<void> _cycleRepeat() async {
    final handler = widget.audioHandler;
    if (handler == null) {
      final next = switch (_activePlayer.loopMode) {
        LoopMode.off => LoopMode.all,
        LoopMode.all => LoopMode.one,
        LoopMode.one => LoopMode.off,
      };
      await _activePlayer.setLoopMode(next);
    } else {
      await handler.cycleRepeatMode();
    }
    if (mounted) setState(() {});
  }

  String get _repeatLabel {
    final mode = widget.audioHandler?.repeatMode ?? switch (_activePlayer.loopMode) {
      LoopMode.all => AudioServiceRepeatMode.all,
      LoopMode.one => AudioServiceRepeatMode.one,
      _ => AudioServiceRepeatMode.none,
    };
    return switch (mode) {
      AudioServiceRepeatMode.all => 'Repeat all',
      AudioServiceRepeatMode.one => 'Repeat one',
      _ => 'Repeat off',
    };
  }

  Future<void> _openNowPlaying() async {
    if (_currentIndex == null || _currentIndex! >= _tracks.length) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _nowPlayingPage(),
    ));
  }

  Widget _nowPlayingPage() {
    final track = _tracks[_currentIndex!];
    final shuffle = widget.audioHandler?.shuffleEnabled ?? _activePlayer.shuffleModeEnabled;
    final repeat = _repeatLabel;
    return Scaffold(
      appBar: AppBar(title: const Text('NOW PLAYING'), centerTitle: true),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 20, 26, 28),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Container(width: 270, height: 270,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(34),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [beatzaPurple, Color(0xFF30204D), beatzaCyan]),
              boxShadow: [BoxShadow(color: beatzaPurple.withValues(alpha: 0.25), blurRadius: 40, spreadRadius: 4)]),
            child: const Icon(Icons.graphic_eq_rounded, size: 112, color: Colors.white)),
          Column(children: [
            Text(track.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text(track.artist, style: const TextStyle(color: Colors.white54)),
          ]),
          Column(children: [
            Slider(value: _duration.inMilliseconds <= 0 ? 0 : _position.inMilliseconds.clamp(0, _duration.inMilliseconds).toDouble(),
              max: _duration.inMilliseconds <= 0 ? 1 : _duration.inMilliseconds.toDouble(),
              onChanged: (value) => setState(() => _position = Duration(milliseconds: value.round())),
              onChangeEnd: (value) => _player?.seek(Duration(milliseconds: value.round()))),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(_formatDuration(_position), style: const TextStyle(fontSize: 11, color: Colors.white54)),
              Text(_formatDuration(_duration), style: const TextStyle(fontSize: 11, color: Colors.white54)),
            ]),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(tooltip: 'Shuffle', onPressed: _toggleShuffle,
              icon: Icon(Icons.shuffle_rounded, color: shuffle ? beatzaCyan : Colors.white54, size: 25)),
            IconButton(tooltip: 'Previous', onPressed: _playPrevious, icon: const Icon(Icons.skip_previous_rounded, size: 38)),
            Container(width: 68, height: 68, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [beatzaPurple, beatzaCyan])),
              child: IconButton(onPressed: () async {
                if (_isPlaying) { await (widget.audioHandler?.pause() ?? _activePlayer.pause()); }
                else { await (widget.audioHandler?.play() ?? _activePlayer.play()); }
                if (mounted) setState(() => _isPlaying = !_isPlaying);
              }, icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 36))),
            IconButton(tooltip: 'Next', onPressed: _playNext, icon: const Icon(Icons.skip_next_rounded, size: 38)),
            IconButton(tooltip: repeat, onPressed: _cycleRepeat,
              icon: Icon(Icons.repeat_rounded, color: repeat == 'Repeat off' ? Colors.white54 : beatzaCyan, size: 25)),
          ]),
          Text(repeat, style: const TextStyle(fontSize: 11, color: Colors.white54)),
        ]),
      )),
    );
  }

  String _formatDuration(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _toggleLike(LocalTrack track) async {
    setState(() {
      if (!_likedPaths.add(track.path)) _likedPaths.remove(track.path);
    });
    await _saveLibrary();
  }

  Future<void> _removeTrack(LocalTrack track) async {
    if (_currentIndex != null && _tracks[_currentIndex!].path == track.path) {
      await _player?.stop();
      _currentIndex = null;
      _isPlaying = false;
    }
    setState(() {
      _tracks.removeWhere((item) => item.path == track.path);
      _likedPaths.remove(track.path);
      _recentPaths.remove(track.path);
    });
    await _saveLibrary();
  }

  @override
  void dispose() {
    _playerStateSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _mediaItemSubscription?.cancel();
    _fallbackPlayer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_homePage(), _searchPage(), _libraryPage()];
    return Scaffold(
      body: SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_currentIndex != null && _currentIndex! < _tracks.length) _miniPlayer(),
        NavigationBar(
          height: 66, selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded, color: beatzaCyan), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
            NavigationDestination(icon: Icon(Icons.library_music_outlined), label: 'Library'),
          ],
        ),
      ]),
    );
  }

  Widget _homePage() => CustomScrollView(
    key: const PageStorageKey('beatza-home'),
    slivers: [SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      sliver: SliverList(delegate: SliverChildListDelegate([
        _brandHeader(), const SizedBox(height: 28),
        Text('YOUR MUSIC. YOUR WORLD.', style: TextStyle(color: beatzaCyan.withValues(alpha: 0.9), fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
        const SizedBox(height: 7),
        Text('Feel the rhythm.', style: GoogleFonts.poppins(fontSize: 27, fontWeight: FontWeight.w700)),
        Text('Your personal music, ready when you are.', style: TextStyle(color: Colors.white.withValues(alpha: 0.55))),
        const SizedBox(height: 20), _searchPrompt(), const SizedBox(height: 22),
        _categorySelector(), const SizedBox(height: 27),
        _sectionHeading('Your local music', 'Tracks stored on this device'), const SizedBox(height: 12),
        _importCard(), const SizedBox(height: 24),
        _sectionHeading('Made for your mood', 'Explore your sound'), const SizedBox(height: 14),
        _moodCards(), const SizedBox(height: 24),
        _sectionHeading('Your shortcuts', 'Pick up where you left off'), const SizedBox(height: 12),
        _shortcutCards(),
      ])),
    )],
  );

  Widget _brandHeader() => Row(children: [
    Container(height: 43, width: 43, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: const LinearGradient(colors: [beatzaPurple, beatzaCyan])), child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 27)),
    const SizedBox(width: 11),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('BEATZA', style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2)),
      Text('FEEL EVERY BEAT.', style: GoogleFonts.poppins(fontSize: 8, letterSpacing: 2, color: beatzaCyan, fontWeight: FontWeight.w600)),
    ]),
    const Spacer(),
    IconButton(tooltip: 'Import music', onPressed: _importAudio, icon: const Icon(Icons.add_rounded), style: IconButton.styleFrom(backgroundColor: beatzaSurface)),
  ]);

  Widget _searchPrompt() => InkWell(
    borderRadius: BorderRadius.circular(16), onTap: () => setState(() => _tab = 1),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: 0.06))),
      child: Row(children: [
        const Icon(Icons.search_rounded, color: beatzaCyan), const SizedBox(width: 11),
        Text('Search your imported music...', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12)),
      ]),
    ),
  );

  Widget _categorySelector() => SizedBox(height: 39, child: ListView.separated(
    scrollDirection: Axis.horizontal, itemCount: _categories.length,
    separatorBuilder: (_, __) => const SizedBox(width: 9),
    itemBuilder: (context, index) {
      final selected = _category == index;
      return ChoiceChip(
        label: Text(_categories[index]), selected: selected,
        onSelected: (_) => setState(() => _category = index), showCheckmark: false,
        selectedColor: beatzaPurple, backgroundColor: beatzaSurface,
        side: BorderSide(color: selected ? beatzaPurple : Colors.white.withValues(alpha: 0.07)),
        labelStyle: TextStyle(color: selected ? Colors.white : Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      );
    },
  ));

  Widget _sectionHeading(String title, String subtitle) => Row(children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      const SizedBox(height: 3),
      Text(subtitle, style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.45))),
    ])),
  ]);

  Widget _importCard() => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: beatzaPurple.withValues(alpha: 0.35))),
    child: Row(children: [
      Container(height: 48, width: 48, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: beatzaPurple.withValues(alpha: 0.18)), child: const Icon(Icons.library_music_rounded, color: beatzaCyan, size: 26)),
      const SizedBox(width: 13),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Bring your music', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text('${_tracks.length} tracks in your library', style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ])),
      FilledButton(
        onPressed: _isImporting ? null : _importAudio,
        style: FilledButton.styleFrom(backgroundColor: beatzaPurple, visualDensity: VisualDensity.compact),
        child: _isImporting ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Import'),
      ),
    ]),
  );

  Widget _moodCards() {
    final moods = [
      (title: 'Chill Vibes', icon: Icons.nightlight_round, color: const Color(0xFF49336F)),
      (title: 'Feel Good', icon: Icons.wb_sunny_rounded, color: const Color(0xFF74452D)),
      (title: 'Heart Touch', icon: Icons.favorite_rounded, color: const Color(0xFF71334C)),
    ];
    return SizedBox(height: 118, child: ListView.separated(
      scrollDirection: Axis.horizontal, itemCount: moods.length,
      separatorBuilder: (_, __) => const SizedBox(width: 11),
      itemBuilder: (context, index) {
        final mood = moods[index];
        return Container(width: 126, padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: mood.color, borderRadius: BorderRadius.circular(17)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Icon(mood.icon, color: Colors.white, size: 25),
            Text(mood.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        );
      },
    ));
  }

  Widget _trackTile(LocalTrack track, int index) {
    final current = _currentIndex == index;
    final liked = _likedPaths.contains(track.path);
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      tileColor: beatzaSurface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(height: 44, width: 44,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), gradient: const LinearGradient(colors: [Color(0xFF49316B), Color(0xFF17606B)])),
        child: Icon(current && _isPlaying ? Icons.equalizer_rounded : Icons.music_note_rounded, color: Colors.white)),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      subtitle: Text(track.artist, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: SizedBox(width: 88, child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        IconButton(tooltip: liked ? 'Unlike' : 'Like', visualDensity: VisualDensity.compact, onPressed: () => _toggleLike(track),
          icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: liked ? beatzaPurple : Colors.white54, size: 19)),
        IconButton(tooltip: 'Play', visualDensity: VisualDensity.compact, onPressed: () => _playTrack(index),
          icon: Icon(current && _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: beatzaCyan)),
      ])),
      onTap: () => _playTrack(index),
    ));
  }

  Widget _shortcutCards() => Row(children: [
    Expanded(child: _shortcut('Liked Songs', Icons.favorite_rounded, () => setState(() => _tab = 2))),
    const SizedBox(width: 11),
    Expanded(child: _shortcut('Your Library', Icons.library_music_rounded, () => setState(() => _tab = 2))),
  ]);

  Widget _shortcut(String title, IconData icon, VoidCallback onTap) => InkWell(
    borderRadius: BorderRadius.circular(15), onTap: onTap,
    child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: beatzaPurple, size: 24), const SizedBox(height: 11),
        Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      ])),
  );

  Widget _miniPlayer() {
    final track = _tracks[_currentIndex!];
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 0), padding: const EdgeInsets.fromLTRB(12, 8, 8, 7),
      decoration: BoxDecoration(color: const Color(0xFF20202D), borderRadius: const BorderRadius.vertical(top: Radius.circular(14)), border: Border.all(color: Colors.white.withValues(alpha: 0.07))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(height: 37, width: 37, decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), gradient: const LinearGradient(colors: [beatzaPurple, beatzaCyan])), child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 20)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
            Text(track.artist, style: const TextStyle(fontSize: 9, color: Colors.white54)),
          ])),
          IconButton(tooltip: 'Now playing', visualDensity: VisualDensity.compact, onPressed: _openNowPlaying, icon: const Icon(Icons.open_in_full_rounded, color: beatzaPurple)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: _playPrevious, icon: const Icon(Icons.skip_previous_rounded, color: Colors.white70)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () => _isPlaying ? (widget.audioHandler?.pause() ?? _activePlayer.pause()) : (widget.audioHandler?.play() ?? _activePlayer.play()),
            icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: beatzaCyan)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: _playNext, icon: const Icon(Icons.skip_next_rounded, color: Colors.white70)),
        ]),
        if (_duration.inMilliseconds > 0) SliderTheme(
          data: SliderTheme.of(context).copyWith(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4), overlayShape: SliderComponentShape.noOverlay),
          child: Slider(
            min: 0, max: _duration.inMilliseconds.toDouble(),
            value: _position.inMilliseconds.clamp(0, _duration.inMilliseconds).toDouble(),
            onChanged: (value) => setState(() => _position = Duration(milliseconds: value.round())),
            onChangeEnd: (value) => _player?.seek(Duration(milliseconds: value.round())),
          ),
        ),
      ]),
    );
  }

  Widget _searchPage() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Search', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
      const SizedBox(height: 7),
      Text('Find music you imported to this device.', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
      const SizedBox(height: 20),
      TextField(
        onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
        decoration: InputDecoration(hintText: 'Search your songs...', hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
          prefixIcon: const Icon(Icons.search_rounded, color: beatzaCyan), filled: true, fillColor: beatzaSurface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)),
      ),
      const SizedBox(height: 20),
      Expanded(child: _filteredTracks.isEmpty
        ? _emptyState(Icons.search_rounded, 'No matching tracks', 'Import audio files or try another search.')
        : ListView(children: [for (final track in _filteredTracks) _trackTile(track, _tracks.indexOf(track))])),
    ]),
  );

  Widget _emptyState(IconData icon, String title, String subtitle) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 42, color: beatzaPurple), const SizedBox(height: 12),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 5),
      Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ])),
  );

  Widget _libraryPage() {
    final liked = _tracks.where((track) => _likedPaths.contains(track.path)).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Your Library', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
        const SizedBox(height: 7),
        Text('Your music collection, all in one place.', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _libraryStat('All tracks', _tracks.length.toString(), Icons.library_music_rounded)),
          const SizedBox(width: 10),
          Expanded(child: _libraryStat('Liked', liked.length.toString(), Icons.favorite_rounded)),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          const Expanded(child: Text('All music', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          TextButton.icon(onPressed: _importAudio, icon: const Icon(Icons.add_rounded, size: 17), label: const Text('Import')),
        ]),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 11))),
        Expanded(child: _tracks.isEmpty
          ? _emptyState(Icons.headphones_rounded, 'Your library is waiting', 'Tap Import to add audio files stored on your device.')
          : ListView(children: [
              for (var i = 0; i < _tracks.length; i++)
                Dismissible(
                  key: ValueKey(_tracks[i].path), direction: DismissDirection.endToStart,
                  background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(color: Colors.redAccent.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent)),
                  onDismissed: (_) => _removeTrack(_tracks[i]),
                  child: _trackTile(_tracks[i], i),
                ),
            ])),
      ]),
    );
  }

  Widget _libraryStat(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Icon(icon, color: beatzaCyan, size: 20), const SizedBox(width: 9),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]),
  );

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }
}
