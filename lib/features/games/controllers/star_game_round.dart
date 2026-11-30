import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:numi/features/games/models/star_game.dart';

enum StarGamePhase { countdown, question, feedback, result }

class StarGameRound extends ChangeNotifier {
  StarGameRound({required this.questions, required this.onFinish}) {
    _countDown();
  }

  final List<StarGameQuestion> questions;
  final ValueChanged<StarGameRecord> onFinish;
  final clock = ValueNotifier(Duration.zero);
  final _stopwatch = Stopwatch();
  final _optionIds = <String>[];

  Timer? _phaseTimer;
  Timer? _clockTimer;
  StarGamePhase phase = StarGamePhase.countdown;
  bool paused = false;
  int countdown = 3;
  int index = 0;
  int correct = 0;
  String? selectedOptionId;
  int _correctStreak = 0;
  bool _reduceFeedbackMotion = false;

  StarGameQuestion get question => questions[index];
  List<String> get submittedOptionIds => List.unmodifiable(_optionIds);
  bool get streakCelebration => _correctStreak > 0 && _correctStreak % 3 == 0;
  bool get perfectRound => correct == questions.length;

  Duration get feedbackDuration {
    if (question.correctOptionId == null) {
      return const Duration(milliseconds: 350);
    }
    if (selectedOptionId != question.correctOptionId) {
      return const Duration(milliseconds: 1100);
    }
    if (_reduceFeedbackMotion) return const Duration(milliseconds: 550);
    if (perfectRound) return const Duration(milliseconds: 1040);
    if (streakCelebration) return const Duration(milliseconds: 910);
    return const Duration(milliseconds: 670);
  }

  bool answer(String optionId, {bool reduceMotion = false}) {
    if (paused ||
        phase != StarGamePhase.question ||
        !question.options.any((option) => option.id == optionId)) {
      return false;
    }
    _stopClock();
    selectedOptionId = optionId;
    _optionIds.add(optionId);
    _reduceFeedbackMotion = reduceMotion;
    if (optionId == question.correctOptionId) {
      correct++;
      _correctStreak++;
    } else {
      _correctStreak = 0;
    }
    phase = StarGamePhase.feedback;
    _showFeedback();
    notifyListeners();
    return true;
  }

  void pause() {
    if (paused || phase == StarGamePhase.result) return;
    paused = true;
    _phaseTimer?.cancel();
    _stopClock();
    notifyListeners();
  }

  void resume() {
    if (!paused) return;
    paused = false;
    switch (phase) {
      case StarGamePhase.countdown:
        _countDown();
      case StarGamePhase.question:
        _startClock();
      case StarGamePhase.feedback:
        _showFeedback();
      case StarGamePhase.result:
        break;
    }
    notifyListeners();
  }

  void _countDown() {
    _phaseTimer = Timer(const Duration(seconds: 1), () {
      countdown--;
      if (countdown == 0) {
        phase = StarGamePhase.question;
        _startClock();
      } else {
        _countDown();
      }
      notifyListeners();
    });
  }

  void _showFeedback() {
    _phaseTimer = Timer(feedbackDuration, () {
      if (index + 1 == questions.length) {
        phase = StarGamePhase.result;
        onFinish(StarGameRecord(correct: correct, elapsed: _stopwatch.elapsed));
      } else {
        index++;
        selectedOptionId = null;
        phase = StarGamePhase.question;
        _startClock();
      }
      notifyListeners();
    });
  }

  void _startClock() {
    _stopwatch.start();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      clock.value = _stopwatch.elapsed;
    });
  }

  void _stopClock() {
    _stopwatch.stop();
    _clockTimer?.cancel();
    clock.value = _stopwatch.elapsed;
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _clockTimer?.cancel();
    _stopwatch.stop();
    clock.dispose();
    super.dispose();
  }
}
