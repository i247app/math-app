import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:numi/core/extension/localization_extension.dart';
import 'package:numi/core/localization/app_keys.dart';
import 'package:numi/core/network/network_client.dart';
import 'package:numi/features/games/controllers/star_game_progress.dart';
import 'package:numi/features/games/controllers/star_game_round.dart';
import 'package:numi/features/games/data/star_game_api.dart';
import 'package:numi/features/games/models/star_game.dart';
import 'package:numi/features/games/widgets/star_game_art.dart';
import 'package:numi/features/games/widgets/star_game_controls.dart';
import 'package:numi/features/games/widgets/star_game_play_view.dart';
import 'package:numi/features/games/widgets/star_game_result_view.dart';

class StarGameScreen extends StatefulWidget {
  const StarGameScreen({
    super.key,
    required this.initialLevel,
    required this.progress,
    this.api,
  });

  final StarGameLevel initialLevel;
  final StarGameProgress progress;
  final StarGameApi? api;

  @override
  State<StarGameScreen> createState() => _StarGameScreenState();
}

class _StarGameScreenState extends State<StarGameScreen>
    with WidgetsBindingObserver {
  late StarGameLevel _level;
  StarGameRound? _round;
  StarGameSession? _session;
  Duration? _finishedTime;
  StarGameRecord? _result;
  bool _requestFailed = false;
  bool _newRecord = false;
  bool _unlockedNext = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startRound(widget.initialLevel);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _round?.pause();
  }

  void _startRound(StarGameLevel level) {
    _round?.dispose();
    _round = null;
    _level = level;
    _session = null;
    _finishedTime = null;
    _result = null;
    _requestFailed = false;
    _newRecord = false;
    _unlockedNext = false;
    final api = widget.api;
    if (api != null) {
      unawaited(_loadRound(api, level));
    } else {
      _installRound(buildStarGameQuestions(level));
    }
  }

  Future<void> _loadRound(StarGameApi api, StarGameLevel level) async {
    try {
      final session = await api.start(level);
      if (!mounted) return;
      setState(() {
        _session = session;
        _installRound(session.questions);
      });
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) _round?.pause();
    } on NetworkException {
      if (mounted) setState(() => _requestFailed = true);
    }
  }

  void _installRound(List<StarGameQuestion> questions) {
    _round = StarGameRound(
      questions: questions,
      onFinish: (result) {
        if (_session == null) {
          _saveResult(result);
          return;
        }
        _finishedTime = result.elapsed;
        unawaited(_submitRound());
      },
    );
  }

  Future<void> _submitRound() async {
    final api = widget.api;
    final session = _session;
    final round = _round;
    final elapsed = _finishedTime;
    if (api == null || session == null || round == null || elapsed == null) {
      return;
    }
    try {
      final correct = await api.submit(session, round.submittedOptionIds);
      if (!mounted) return;
      setState(
        () => _saveResult(StarGameRecord(correct: correct, elapsed: elapsed)),
      );
    } on NetworkException {
      if (mounted) setState(() => _requestFailed = true);
    }
  }

  void _saveResult(StarGameRecord result) {
    final next = _level.next;
    final wasLocked = next != null && !widget.progress.isUnlocked(next);
    _result = result;
    _newRecord = widget.progress.record(_level, result);
    _unlockedNext = wasLocked && widget.progress.isUnlocked(next);
  }

  void _restart(StarGameLevel level) => setState(() => _startRound(level));

  void _retryRequest() {
    if (!_requestFailed) return;
    if (_finishedTime != null) {
      setState(() => _requestFailed = false);
      unawaited(_submitRound());
    } else {
      _restart(_level);
    }
  }

  void _exit() => Navigator.of(context).pop();

  Widget _buildStage(double height, StarGameRound? round) {
    final submitting = round?.phase == StarGamePhase.result;
    if (round == null || (submitting && _result == null)) {
      return _RequestView(
        messageKey: _requestFailed
            ? (submitting ? AppKeys.gamesSubmitFailed : AppKeys.gamesLoadFailed)
            : (submitting
                  ? AppKeys.gamesSubmittingRound
                  : AppKeys.gamesLoadingRound),
        onRetry: _requestFailed ? _retryRequest : null,
        onExit: _exit,
      );
    }
    if (round.paused) {
      return _PauseView(onResume: round.resume, onExit: _exit);
    }
    final result = _result;
    if (result == null) {
      return StarGamePlayView(
        level: _level,
        round: round,
        height: height,
        onPause: round.pause,
        onAnswer: (choice) {
          if (round.answer(
            choice,
            reduceMotion: MediaQuery.disableAnimationsOf(context),
          )) {
            HapticFeedback.selectionClick();
          }
        },
      );
    }

    final next = _level.next;
    return ListenableBuilder(
      listenable: widget.progress,
      builder: (context, _) => StarGameResultView(
        level: _level,
        result: result,
        best: widget.progress.best(_level) ?? result,
        newRecord: _newRecord,
        unlockedNext: _unlockedNext,
        onNext:
            next != null && result.stars > 0 && widget.progress.isUnlocked(next)
            ? () => _restart(next)
            : null,
        onReplay: () => _restart(_level),
        onExit: _exit,
        onRetrySave: widget.progress.saveFailed
            ? widget.progress.retrySave
            : null,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _round?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final round = _round;
    return round == null
        ? _buildScreen(null)
        : ListenableBuilder(
            listenable: round,
            builder: (context, _) => _buildScreen(round),
          );
  }

  Widget _buildScreen(StarGameRound? round) => PopScope<void>(
    canPop: round == null || round.phase == StarGamePhase.result,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) round?.pause();
    },
    child: Scaffold(
      backgroundColor: starGameInk,
      body: StarGameSky(
        backdrop: _result == null
            ? const StarGamePlayBackdrop()
            : const StarGameBackdrop(),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = (constraints.maxHeight - 32).clamp(
                0.0,
                double.infinity,
              );
              return SingleChildScrollView(
                key: ValueKey(
                  round?.phase == StarGamePhase.result ? null : round?.index,
                ),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 460,
                      minHeight: height,
                    ),
                    child: _buildStage(height, round),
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

class _RequestView extends StatelessWidget {
  const _RequestView({
    required this.messageKey,
    this.onRetry,
    required this.onExit,
  });

  final String messageKey;
  final VoidCallback? onRetry;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onRetry == null)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: CircularProgressIndicator(color: starGameGold),
          ),
        Semantics(
          liveRegion: true,
          child: Text(
            context.getText(messageKey),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          StarGameButton(
            label: context.getText(AppKeys.retry),
            icon: Icons.refresh_rounded,
            onPressed: onRetry,
          ),
        ],
        TextButton(
          onPressed: onExit,
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          child: Text(context.getText(AppKeys.gamesBackToMap)),
        ),
      ],
    ),
  );
}

class _PauseView extends StatelessWidget {
  const _PauseView({required this.onResume, required this.onExit});

  final VoidCallback onResume;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: starGamePanel,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: starGameLine),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.pause_circle_filled_rounded,
            color: starGameGold,
            size: 55,
          ),
          const SizedBox(height: 10),
          Text(
            context.getText(AppKeys.gamesPaused),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 22),
          StarGameButton(
            label: context.getText(AppKeys.gamesResume),
            icon: Icons.play_arrow_rounded,
            onPressed: onResume,
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: onExit,
            style: TextButton.styleFrom(foregroundColor: starGameMuted),
            child: Text(context.getText(AppKeys.gamesBackToMap)),
          ),
        ],
      ),
    ),
  );
}
