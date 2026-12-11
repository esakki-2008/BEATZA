import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// Bridges local audio playback to Android media controls and lock-screen UI.
class BeatzaAudioHandler extends BaseAudioHandler with SeekHandler {
  BeatzaAudioHandler() {
    _eventSubscription = player.playbackEventStream.listen(_broadcastState);
  }

  final AudioPlayer player = AudioPlayer();
  StreamSubscription<PlaybackEvent>? _eventSubscription;
  List<MediaItem> _items = [];
  bool shuffleEnabled = false;
  AudioServiceRepeatMode repeatMode = AudioServiceRepeatMode.none;
  final Random _random = Random();

  Future<void> toggleShuffle() async {
    shuffleEnabled = !shuffleEnabled;
    await player.setShuffleModeEnabled(shuffleEnabled);
  }

  Future<void> cycleRepeatMode() async {
    repeatMode = switch (repeatMode) {
      AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
      AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
      _ => AudioServiceRepeatMode.none,
    };
    await player.setLoopMode(switch (repeatMode) {
      AudioServiceRepeatMode.all => LoopMode.all,
      AudioServiceRepeatMode.one => LoopMode.one,
      _ => LoopMode.off,
    });
  }

  Future<void> setPlaylist(List<MediaItem> items) async {
    _items = List<MediaItem>.unmodifiable(items);
    queue.add(_items);
  }

  Future<void> _load(int index) async {
    if (index < 0 || index >= _items.length) return;
    final item = _items[index];
    if (item.id.startsWith('data:') || item.id.startsWith('http://') || item.id.startsWith('https://')) {
      await player.setAudioSource(AudioSource.uri(Uri.parse(item.id)));
    } else {
      await player.setFilePath(item.id);
    }
    mediaItem.add(item.copyWith(duration: player.duration));
    _broadcastState(player.playbackEvent);
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _items.length) return;
    await _load(index);
    await play();
  }

  @override
  Future<void> skipToNext() async {
    if (_items.isEmpty) return;
    if (repeatMode == AudioServiceRepeatMode.one) {
      await player.seek(Duration.zero);
      await play();
      return;
    }
    final current = _items.indexWhere((item) => item.id == mediaItem.value?.id);
    final next = shuffleEnabled && _items.length > 1
        ? (() { var value = current; while (value == current) { value = _random.nextInt(_items.length); } return value; })()
        : (current < _items.length - 1 ? current + 1 : (repeatMode == AudioServiceRepeatMode.all ? 0 : current));
    if (next == current && repeatMode != AudioServiceRepeatMode.all && !shuffleEnabled) {
      await player.pause();
      return;
    }
    await skipToQueueItem(next);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_items.isEmpty) return;
    if (player.position > const Duration(seconds: 3)) {
      await player.seek(Duration.zero);
      return;
    }
    final current = _items.indexWhere((item) => item.id == mediaItem.value?.id);
    final previous = shuffleEnabled && _items.length > 1
        ? (() { var value = current; while (value == current) { value = _random.nextInt(_items.length); } return value; })()
        : (current > 0 ? current - 1 : (_items.length - 1));
    await skipToQueueItem(previous);
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  void _broadcastState(PlaybackEvent event) {
    final processingState = switch (player.processingState) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
    final index = _items.indexWhere((item) => item.id == mediaItem.value?.id);
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (player.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: processingState,
      playing: player.playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
      queueIndex: index < 0 ? null : index,
    ));
  }

  @override
  Future<void> onTaskRemoved() async {
    if (!player.playing) await stop();
  }

  Future<void> disposePlayer() async {
    await _eventSubscription?.cancel();
    await player.dispose();
  }
}
