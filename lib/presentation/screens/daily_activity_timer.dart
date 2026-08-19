import 'dart:async';

import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../theme/app_colors.dart';

import '../../models/user_daily_activity.dart';
import '../../widgets/gradient_background.dart';

class DailyActivityTimerPage extends StatefulWidget {
  final UserDailyActivity item;

  const DailyActivityTimerPage({super.key, required this.item});

  @override
  State<DailyActivityTimerPage> createState() =>
      _DailyActivityTimerPageState();
}

class _DailyActivityTimerPageState extends State<DailyActivityTimerPage> {
  static const int _defaultMinutes = 5;

  late final int _totalSeconds;
  late int _remainingSeconds;
  Timer? _timer;
  bool _isRunning = false;
  bool _isFinished = false;
  YoutubePlayerController? _videoController;

  @override
  void initState() {
    super.initState();
    final minutes = widget.item.activity.durationMinutes ?? _defaultMinutes;
    _totalSeconds = minutes * 60;
    _remainingSeconds = _totalSeconds;

    final videoUrl = widget.item.activity.videoUrl;
    final videoId = videoUrl == null
        ? null
        : YoutubePlayer.convertUrlToId(videoUrl);
    if (videoId != null) {
      _videoController = YoutubePlayerController(
        initialVideoId: videoId,
        flags: const YoutubePlayerFlags(autoPlay: false, mute: false),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _videoController?.dispose();
    super.dispose();
  }

  void _start() {
    if (_isRunning || _isFinished) return;
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remainingSeconds <= 1) {
        _timer?.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
          _isFinished = true;
        });
        return;
      }
      setState(() => _remainingSeconds -= 1);
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = _totalSeconds;
      _isRunning = false;
      _isFinished = false;
    });
  }

  Future<void> _handleExitAttempt() async {
    if (!_isRunning) {
      Navigator.pop(context, false);
      return;
    }

    final leave = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogSurface,
 title: Text(
          'Leave activity?',
          style: TextStyle(color: context.colors.ink),
        ),
 content: Text(
          'Your timer is still running. If you leave now, this activity will not be marked as completed.',
          style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
 child: Text(
              'Keep going',
              style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
 child: Text(
              'Leave',
              style: TextStyle(color: context.colors.danger),
            ),
          ),
        ],
      ),
    );

    if (leave == true && mounted) {
      _timer?.cancel();
      Navigator.pop(context, false);
    }
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _totalSeconds == 0
        ? 0.0
        : 1 - (_remainingSeconds / _totalSeconds);

    return PopScope(
      canPop: !_isRunning,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleExitAttempt();
      },
      child: GradientBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: Image.asset(
                'assets/images/back.png',
                height: 24,
                width: 24,
              ),
              onPressed: _handleExitAttempt,
            ),
            title: Text(
              widget.item.activity.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
 style: TextStyle(
                color: context.colors.ink,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                  if (_videoController != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: YoutubePlayer(
                        controller: _videoController!,
                        showVideoProgressIndicator: true,
                        progressIndicatorColor: context.colors.accent,
                        progressColors: ProgressBarColors(
                          playedColor: context.colors.accent,
                          handleColor: context.colors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (widget.item.activity.description.isNotEmpty) ...[
                    Text(
                      widget.item.activity.description,
                      textAlign: TextAlign.center,
 style: TextStyle(
                        color: context.colors.ink.withValues(alpha: 0.70),
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 36),
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 220,
                          height: 220,
                          child: CircularProgressIndicator(
                            value: progress.clamp(0.0, 1.0),
                            strokeWidth: 10,
                            backgroundColor: context.colors.ink.withValues(
                              alpha: 0.12,
                            ),
 valueColor: AlwaysStoppedAnimation(
                              context.colors.accent,
                            ),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatTime(_remainingSeconds),
 style: TextStyle(
                                color: context.colors.ink,
                                fontSize: 40,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _isFinished
                                  ? 'Completed!'
                                  : _isRunning
                                  ? 'In progress'
                                  : 'Ready when you are',
                              style: TextStyle(
                                color: context.colors.ink.withValues(alpha: 0.62),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  if (_isFinished)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.colors.ink,
                          foregroundColor: context.colors.inkInverse,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Finish',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                (_remainingSeconds == _totalSeconds &&
                                    !_isRunning)
                                ? null
                                : _reset,
                            icon: const Icon(Icons.replay),
                            label: const Text('Reset'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.colors.ink,
                              side: BorderSide(
                                color: context.colors.ink.withValues(alpha: 0.35),
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isRunning ? _pause : _start,
                            icon: Icon(
                              _isRunning ? Icons.pause : Icons.play_arrow,
                            ),
                            label: Text(_isRunning ? 'Pause' : 'Start'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: context.colors.ink,
                              foregroundColor: context.colors.inkInverse,
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
 child: Text(
                        'Mark as done now',
                        style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54)),
                      ),
                    ),
                  ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
