import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../services/audio_storage.dart';

class AudioNotePlayer extends StatefulWidget {
  final String reference;

  const AudioNotePlayer({super.key, required this.reference});

  @override
  State<AudioNotePlayer> createState() => _AudioNotePlayerState();
}

class _AudioNotePlayerState extends State<AudioNotePlayer> {
  final AudioPlayer _player = AudioPlayer();
  PlayerState _state = PlayerState.stopped;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _state = state);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _state = PlayerState.stopped);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    if (_state == PlayerState.playing) {
      await _player.pause();
      return;
    }
    setState(() => _loading = true);
    try {
      final file = await AudioStorage.resolve(widget.reference);
      if (file == null) {
        throw const FileSystemException('找不到本机录音文件');
      }
      await _player.play(DeviceFileSource(file.path));
    } catch (error) {
      debugPrint('播放录音失败: $error');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('无法播放这段录音')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final playing = _state == PlayerState.playing;
    return ListTile(
      leading: IconButton(
        tooltip: playing ? '暂停录音' : '播放录音',
        onPressed: _loading ? null : _togglePlayback,
        icon: _loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                playing
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
              ),
      ),
      title: Text(playing ? '正在播放录音' : '录音'),
      subtitle: Text(
        widget.reference.startsWith(localAudioPrefix)
            ? '保存在本机'
            : widget.reference,
      ),
      contentPadding: EdgeInsets.zero,
    );
  }
}
