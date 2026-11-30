import 'package:material_ui/material_ui.dart';
import 'package:numi/core/extension/localization_extension.dart';
import 'package:numi/core/localization/app_keys.dart';
import 'package:numi/features/games/controllers/star_game_round.dart';
import 'package:numi/features/games/models/star_game.dart';
import 'package:numi/features/games/widgets/star_game_answer_gem.dart';
import 'package:numi/features/games/widgets/star_game_art.dart';

class StarGameDetailedQuestion extends StatelessWidget {
  const StarGameDetailedQuestion({
    super.key,
    required this.level,
    required this.round,
    required this.constellationHeight,
    required this.onAnswer,
  });

  final StarGameLevel level;
  final StarGameRound round;
  final double constellationHeight;
  final ValueChanged<String> onAnswer;

  @override
  Widget build(BuildContext context) {
    final question = round.question;
    final accent = starGameAccent(level);
    final feedback = round.phase == StarGamePhase.feedback;
    final correctId = feedback ? question.correctOptionId : null;
    final selectedId = round.selectedOptionId;
    final right = correctId != null && selectedId == correctId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: constellationHeight,
          child: Semantics(
            label: context.getText(level.nameKey),
            image: true,
            child: StarGameConstellation(level: level, lit: round.correct),
          ),
        ),
        Container(
          key: const ValueKey('star-game-question-panel'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: starGameInk.withValues(alpha: .87),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: .65)),
            boxShadow: [
              BoxShadow(color: accent.withValues(alpha: .18), blurRadius: 14),
            ],
          ),
          child: Text(
            _keepDigitGroupsTogether(question.text),
            semanticsLabel: question.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w900,
              height: 1.18,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 26),
          child: correctId == null
              ? null
              : Semantics(
                  liveRegion: true,
                  child: Center(
                    child: Text(
                      context.getText(
                        right ? AppKeys.gamesCorrect : AppKeys.gamesIncorrect,
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
        ),
        for (final (index, option) in question.options.indexed) ...[
          if (index > 0) const SizedBox(height: 8),
          _AnswerCard(
            option: option,
            selected: option.id == selectedId,
            correct: option.id == correctId,
            wrong: correctId != null && option.id == selectedId && !right,
            onTap: feedback ? null : () => onAnswer(option.id),
          ),
        ],
      ],
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.option,
    required this.selected,
    required this.correct,
    required this.wrong,
    required this.onTap,
  });

  final StarGameOption option;
  final bool selected;
  final bool correct;
  final bool wrong;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tone = correct
        ? StarGameAnswerTone.correct
        : wrong
        ? StarGameAnswerTone.wrong
        : StarGameAnswerTone.sapphire;
    final highlighted = correct || selected;
    final short = option.text.length <= 12;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: highlighted ? const Color(0xFF202E60) : const Color(0xED111E4A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: tone.rim.withValues(alpha: highlighted ? 1 : .54),
            width: highlighted ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('star-game-answer-${option.id}'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 28,
                    child: correct || wrong
                        ? Icon(
                            correct ? Icons.check_rounded : Icons.close_rounded,
                            color: tone.rim,
                            size: 24,
                          )
                        : CustomPaint(
                            painter: StarGameAnswerGem(tone: tone, charge: 0),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _keepDigitGroupsTogether(option.text),
                      semanticsLabel: option.text,
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: short ? starGameNumberFont : null,
                        fontSize: short ? 25 : 18,
                        fontWeight: short ? FontWeight.w900 : FontWeight.w700,
                        height: 1.22,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final _digitGroupSpace = RegExp(r'(?<=\d)[ \u202f](?=\d{3}(?!\d))');

String _keepDigitGroupsTogether(String text) =>
    text.replaceAll(_digitGroupSpace, '\u00a0');
