import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:numi/core/localization/lingo_provider.dart';
import 'package:numi/core/localization/lingo_scope.dart';
import 'package:numi/core/network/network_client.dart';
import 'package:numi/features/games/controllers/star_game_progress.dart';
import 'package:numi/features/games/data/star_game_api.dart';
import 'package:numi/features/games/models/star_game.dart';
import 'package:numi/features/games/screens/star_game_screen.dart';

void main() {
  test('six map levels request levels 1–3 for grades 4 and 5', () async {
    final network = _GameNetwork();
    final api = StarGameApi(profileId: 42, client: network);
    for (final level in StarGameLevel.values) {
      await api.start(level);
    }
    expect(network.starts, [
      for (final grade in [4, 5])
        for (final level in [1, 2, 3])
          {
            'profile_id': 42,
            'grade': grade,
            'level': level,
            'num_questions': 10,
          },
    ]);
  });

  testWidgets(
    'plays nested mixed questions and retries submission with the same IDs',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final network = _GameNetwork(failStartOnce: true, failSubmitOnce: true);
      final progress = StarGameProgress(null);
      final lingo = LingoProvider();
      addTearDown(lingo.dispose);
      addTearDown(progress.dispose);
      await tester.pumpWidget(
        LingoScope(
          lingo: lingo,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: true,
                textScaler: const TextScaler.linear(1.25),
              ),
              child: child!,
            ),
            home: StarGameScreen(
              initialLevel: StarGameLevel.kite,
              progress: progress,
              api: StarGameApi(profileId: 42, client: network),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chưa tải được câu hỏi.'), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      expect(network.starts, hasLength(2));
      expect(network.starts.last, network.starts.first);
      expect(find.text('500 + 500 ='), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('1000'), findsOneWidget);

      for (var index = 0; index < starGameQuestionCount; index++) {
        final sample = _sampleQuestions[index % _sampleQuestions.length];
        if (index % _sampleQuestions.length != 0) {
          expect(find.text(sample.text), findsOneWidget);
          final panel = find.byKey(const ValueKey('star-game-question-panel'));
          expect(tester.getTopLeft(panel).dy, greaterThan(0));
        }
        final option = find.byKey(
          ValueKey('star-game-answer-${sample.choice}-$index'),
        );
        final label = find.descendant(
          of: option,
          matching: find.text(sample.options[sample.choice]),
        );
        if (sample.options[sample.choice].length > 50) {
          expect(tester.getSize(label).height, greaterThan(50));
        }
        await tester.ensureVisible(option);
        await tester.tap(option);
        await tester.pump();
        final duration = switch (sample.correct) {
          null => const Duration(milliseconds: 350),
          final correct when correct == sample.choice => const Duration(
            milliseconds: 550,
          ),
          _ => const Duration(milliseconds: 1100),
        };
        expect(
          find.text('Chính xác!'),
          sample.correct == sample.choice ? findsOneWidget : findsNothing,
        );
        if (sample.correct != null && sample.correct != sample.choice) {
          expect(find.text('Chưa đúng'), findsOneWidget);
        }
        await tester.pump(duration);
      }
      await tester.pumpAndSettle();
      expect(find.text('Chưa nhận được kết quả nộp bài.'), findsOneWidget);
      expect(progress.best(StarGameLevel.kite), isNull);

      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      final request = {
        'profile_id': 42,
        'gsess_id': 5,
        'answers': [
          for (var index = 0; index < 10; index++)
            {
              'question_number': 21 - index,
              'option_ids': [
                '${_sampleQuestions[index % _sampleQuestions.length].choice}-$index',
              ],
            },
        ],
      };
      expect(network.submissions, [request, request]);
      expect(progress.best(StarGameLevel.kite)?.correct, 8);
      expect(progress.best(StarGameLevel.kite)?.stars, 2);
      expect(progress.isUnlocked(StarGameLevel.whale), isTrue);
      expect(find.text('Hoàn thành màn chơi!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

const _sampleQuestions =
    <({String text, List<String> options, int choice, int? correct})>[
      (
        text: '500 + 500 = ?',
        options: ['100', '1001', '900', '1000'],
        choice: 3,
        correct: 3,
      ),
      (
        text: 'Value of 5 in 18,357,827?',
        options: ['10,000', '50,000', '100,000', '1,000'],
        choice: 3,
        correct: 1,
      ),
      (
        text: '424,767,345 ? 424,767,345',
        options: ['>', '<', '≠', '='],
        choice: 3,
        correct: 3,
      ),
      (
        text: '536,122,796 = ?',
        options: [
          '500,000,000 + 30,000,000 + 6,000,000 + 100,000 + 20,000 + 2,000 + 700 + 90',
          '500,000,000 + 40,000,000 + 6,000,000 + 100,000 + 20,000 + 2,000 + 700 + 90 + 6',
          '500,000,000 + 30,000,000 + 6,000,000 + 100,000 + 20,000 + 2,000 + 700 + 90 + 6',
          '50,000,000 + 30,000,000 + 6,000,000 + 100,000 + 20,000 + 2,000 + 700 + 90 + 6',
        ],
        choice: 2,
        correct: 2,
      ),
      (
        text: 'Greatest to least: 881,828,259, 138,109,944, 542,917,985?',
        options: [
          '138,109,944, 542,917,985, 881,828,259',
          '542,917,985, 881,828,259, 138,109,944',
          '881,828,259, 138,109,944, 542,917,985',
          '881,828,259, 542,917,985, 138,109,944',
        ],
        choice: 3,
        correct: null,
      ),
    ];

class _GameNetwork extends NetworkClient {
  _GameNetwork({this.failStartOnce = false, this.failSubmitOnce = false});

  final bool failStartOnce;
  final bool failSubmitOnce;
  final starts = <Map<String, dynamic>>[];
  final submissions = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body, {
    Duration? receiveTimeout,
    bool useGuestToken = false,
    bool returnApiErrorResponse = false,
  }) async {
    switch (path) {
      case '/games/start':
        starts.add(body);
        if (failStartOnce && starts.length == 1) return {'mstatus': 503};
        return {
          'mstatus': 200,
          'game_session': {
            'gsess_id': 5,
            'questions': [
              for (final (index, sample) in [
                ..._sampleQuestions,
                ..._sampleQuestions,
              ].indexed)
                {
                  'question_kind': 'SINGLE_CHOICE',
                  'question_number': 21 - index,
                  'question_text': sample.text,
                  'options': [
                    for (final (position, option) in sample.options.indexed)
                      {'id': '$position-$index', 'text': option},
                  ],
                  if (sample.correct case final correct?)
                    'correct_answer': {
                      'option_ids': ['$correct-$index'],
                    },
                },
            ],
          },
        };
      case '/games/submit':
        submissions.add(body);
        if (failSubmitOnce && submissions.length == 1) return {'mstatus': 503};
        return {
          'mstatus': 200,
          'result': {'correct_number': 8},
        };
      default:
        throw StateError('Unexpected request $path');
    }
  }
}
