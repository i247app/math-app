import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numi/core/localization/app_language.dart';
import 'package:numi/core/localization/lingo_provider.dart';
import 'package:numi/core/localization/lingo_scope.dart';
import 'package:numi/features/exam/models/exam.dart';
import 'package:numi/features/exam/controllers/exam_attempt_controller.dart';
import 'package:numi/features/exam/data/exam_service.dart';
import 'package:numi/features/exam/data/exam_question_audio_settings.dart';
import 'package:numi/features/exam/data/exam_exception.dart';
import 'package:numi/features/exam/data/exam_image_cache.dart';
import 'package:numi/core/theme/app_colors.dart';
import 'package:numi/core/theme/app_theme_colors.dart';
import 'package:numi/features/exam/screens/exam_attempt_screen.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_answer_button.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_answer_grid.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_image_match_card.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_image_choice_card.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_bottom_action_button.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_bottom_bar.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_header.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_set_transition_loader.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_progress_section.dart';
import 'package:numi/features/exam/widgets/assessment/assessment_question_card.dart';
import 'package:numi/features/exam/widgets/shared/attempt_exit_dialog.dart';

class _UnusedExamService implements ExamService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('short assessments fit a 360 by 640 screen', (tester) async {
    const answers = <ExamAnswer>[
      ExamAnswer(id: 'A', text: '2'),
      ExamAnswer(id: 'B', text: '3'),
      ExamAnswer(id: 'C', text: '4'),
      ExamAnswer(id: 'D', text: '5'),
    ];
    final questions = <ExamQuestion>[
      const ExamQuestion(
        questionText: '🍎 🍎 🍎 = ?',
        questionNumber: 1,
        options: answers,
      ),
      const ExamQuestion(
        questionText: '4 = ?',
        questionNumber: 1,
        options: <ExamAnswer>[
          ExamAnswer(id: 'A', text: '🍓🍓🍓'),
          ExamAnswer(id: 'B', text: '🍓🍓🍓🍓'),
          ExamAnswer(id: 'C', text: '🍓🍓🍓🍓🍓'),
          ExamAnswer(id: 'D', text: '🍓🍓'),
        ],
      ),
      const ExamQuestion(
        questionText: '🐝 🐝 🐝 🐝 - 🐝 🐝 = ?',
        questionNumber: 1,
        options: answers,
      ),
      const ExamQuestion(
        questionText: 'Chọn khác loại: 🍎 | 🍐 | 🍌 | 🐟',
        questionNumber: 1,
        options: <ExamAnswer>[
          ExamAnswer(id: 'A', text: '🍎'),
          ExamAnswer(id: 'B', text: '🍐'),
          ExamAnswer(id: 'C', text: '🍌'),
          ExamAnswer(id: 'D', text: '🐟'),
        ],
      ),
    ];
    final cardHeights = <double>[];

    for (final question in questions) {
      await _pumpAssessment(
        tester,
        viewportSize: const Size(360, 640),
        topInset: 24,
        bottomInset: 24,
        examType: examTypeAssessment,
        showQuestionNavigation: false,
        questions: [question],
      );

      final scrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const ValueKey('question-content')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        scrollable.position.maxScrollExtent,
        0,
        reason: question.questionText,
      );
      expect(find.byType(AssessmentAnswerButton), findsNWidgets(4));
      final bottomBar = find.byType(AssessmentBottomBar);
      expect(tester.getBottomLeft(bottomBar).dy, 640);
      final actionLabels = find.descendant(
        of: bottomBar,
        matching: find.byType(Text),
      );
      for (final label in actionLabels.evaluate()) {
        expect(
          tester
              .renderObject<RenderParagraph>(find.byWidget(label.widget))
              .didExceedMaxLines,
          isFalse,
          reason: question.questionText,
        );
      }
      cardHeights.add(
        tester.getSize(find.byType(AssessmentQuestionCard)).height,
      );
      expect(tester.takeException(), isNull, reason: question.questionText);
    }

    expect(
      cardHeights.reduce((a, b) => a > b ? a : b) -
          cardHeights.reduce((a, b) => a < b ? a : b),
      lessThanOrEqualTo(24),
    );
  });

  testWidgets('short list answers fit representative phone heights', (
    tester,
  ) async {
    const question = ExamQuestion(
      questionText: '4 = ?',
      questionNumber: 1,
      options: <ExamAnswer>[
        ExamAnswer(id: 'A', text: '🍓🍓🍓'),
        ExamAnswer(id: 'B', text: '🍓🍓🍓🍓'),
        ExamAnswer(id: 'C', text: '🍓🍓🍓🍓🍓'),
        ExamAnswer(id: 'D', text: '🍓🍓'),
      ],
    );
    const devices = <(Size, double, double)>[
      (Size(375, 667), 20, 0),
      (Size(360, 780), 47, 34),
      (Size(360, 800), 24, 24),
      (Size(375, 812), 44, 34),
      (Size(393, 852), 59, 34),
      (Size(430, 932), 59, 34),
      (Size(390, 844), 47, 34),
      (Size(414, 896), 47, 34),
    ];

    for (final (size, topInset, bottomInset) in devices) {
      await _pumpAssessment(
        tester,
        viewportSize: size,
        topInset: topInset,
        bottomInset: bottomInset,
        examType: examTypeAssessment,
        showQuestionNavigation: false,
        questions: [question],
      );

      final scrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const ValueKey('question-content')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(scrollable.position.maxScrollExtent, 0, reason: '$size');
      expect(
        tester.getBottomLeft(find.byType(AssessmentBottomBar)).dy,
        size.height,
      );
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('list answers grow when a 360 by 800 screen has room', (
    tester,
  ) async {
    await _pumpAssessment(
      tester,
      viewportSize: const Size(360, 800),
      topInset: 36,
      examType: examTypeAssessment,
      showQuestionNavigation: false,
      questions: const [
        ExamQuestion(
          questionText: '4 = ?',
          questionNumber: 1,
          options: <ExamAnswer>[
            ExamAnswer(id: 'A', text: '🐟🐟'),
            ExamAnswer(id: 'B', text: '🐟🐟🐟'),
            ExamAnswer(id: 'C', text: '🐟🐟🐟🐟'),
            ExamAnswer(id: 'D', text: '🐟🐟🐟🐟🐟'),
          ],
        ),
      ],
    );

    for (final answer in find.byType(AssessmentAnswerButton).evaluate()) {
      expect(tester.getSize(find.byWidget(answer.widget)).height, 76);
    }
    final scrollable = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const ValueKey('question-content')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(scrollable.position.maxScrollExtent, 0);
    expect(tester.getBottomLeft(find.byType(AssessmentBottomBar)).dy, 800);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long assessment content remains scrollable on a small screen', (
    tester,
  ) async {
    await _pumpAssessment(
      tester,
      viewportSize: const Size(360, 640),
      topInset: 24,
      bottomInset: 24,
      examType: examTypeAssessment,
      showQuestionNavigation: false,
      questions: [
        ExamQuestion(
          questionText: List.filled(
            8,
            'Một lớp có nhiều học sinh. Hãy đọc kỹ dữ kiện trước khi chọn.',
          ).join(' '),
          questionNumber: 1,
          options: const <ExamAnswer>[
            ExamAnswer(id: 'A', text: 'Đáp án thứ nhất'),
            ExamAnswer(id: 'B', text: 'Đáp án thứ hai'),
            ExamAnswer(id: 'C', text: 'Đáp án thứ ba'),
            ExamAnswer(id: 'D', text: 'Đáp án thứ tư'),
          ],
        ),
      ],
    );

    final scrollableFinder = find
        .descendant(
          of: find.byKey(const ValueKey('question-content')),
          matching: find.byType(Scrollable),
        )
        .first;
    final scrollable = tester.state<ScrollableState>(scrollableFinder);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    final actions = find.byType(AssessmentBottomActionButton);
    expect(actions.hitTestable(), findsNothing);

    await tester.scrollUntilVisible(
      find.byType(AssessmentBottomBar),
      200,
      scrollable: scrollableFinder,
    );
    await tester.pumpAndSettle();

    expect(actions.hitTestable(), findsNWidgets(2));
    expect(tester.getBottomLeft(find.byType(AssessmentBottomBar)).dy, 640);
    expect(
      tester.getTopLeft(actions.first).dy,
      greaterThan(
        tester.getBottomLeft(find.byType(AssessmentAnswerButton).last).dy,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets(
    'set transition remains visible until every new image is decoded',
    (tester) async {
      final providers = {
        'first-image': _PendingQuestionImageProvider(),
        'later-image': _PendingQuestionImageProvider(),
      };
      ExamImageCache.providerOverride = (url, dimension) => providers[url]!;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xFF00AA88), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(1, 1);
      picture.dispose();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        ExamImageCache.providerOverride = null;
        image.dispose();
      });
      final service = _PendingGenerateExamService();
      await _pumpAssessment(
        tester,
        examService: service,
        initialGrade: 2,
        examType: examTypeAssessment,
        questions: _setQuestions('Old set'),
      );
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byType(AssessmentAnswerButton).at(1));
        await tester.pump();
        await tester.tap(find.byType(AssessmentBottomActionButton).last);
        await tester.pump();
      }
      service.completeNextSet(
        grade: 1,
        questions: const [
          ExamQuestion(
            questionText: 'New set question',
            questionNumber: 1,
            questionImageUrl: 'first-image',
            options: [ExamAnswer(id: 'a', text: '1')],
          ),
          ExamQuestion(
            questionText: 'Later question',
            questionNumber: 2,
            options: [ExamAnswer(id: 'a', text: '', imageUrl: 'later-image')],
          ),
        ],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(AssessmentSetTransitionLoader), findsOneWidget);
      expect(find.text('New set question'), findsNothing);
      providers['first-image']!.completer.emit(image);
      await tester.pump();
      expect(find.byType(AssessmentSetTransitionLoader), findsOneWidget);
      providers['later-image']!.completer.emit(image);
      await tester.pumpAndSettle();
      expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
      expect(find.text('New set question'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('image matching stores exact option IDs and enables Continue', (
    tester,
  ) async {
    await _pumpAssessment(
      tester,
      initialGrade: 0,
      examType: examTypeAssessment,
      questions: const [
        ExamQuestion(
          questionText: '10',
          questionNumber: 1,
          options: [
            ExamAnswer(
              id: 'Bank-z',
              text: '',
              imageUrl: 'https://example.test/z.png',
            ),
            ExamAnswer(
              id: 'd',
              text: '',
              imageUrl: 'https://example.test/d.png',
            ),
          ],
        ),
      ],
    );
    final card = find.byType(AssessmentImageMatchCard);
    expect(card, findsOneWidget);
    expect(find.text('Nối số với nhóm hình tương ứng'), findsNothing);
    expect(find.text('10'), findsOneWidget);
    expect(find.byType(AssessmentAnswerGrid), findsNothing);
    expect(find.byKey(const ValueKey('read-question')), findsNothing);
    final continueButton = find.widgetWithText(
      AssessmentBottomActionButton,
      'TIẾP TỤC',
    );
    expect(
      tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
      isNull,
    );

    await tester.tap(find.byKey(const ValueKey('image-match-option-d')));
    await tester.pump();
    expect(tester.widget<AssessmentImageMatchCard>(card).selectedOptionIds, {
      'd',
    });
    expect(
      tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
      isNotNull,
    );

    await tester.tap(find.byKey(const ValueKey('image-match-option-Bank-z')));
    await tester.pump();
    expect(tester.widget<AssessmentImageMatchCard>(card).selectedOptionIds, {
      'Bank-z',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('picture choices show two columns, bottom labels and Play', (
    tester,
  ) async {
    await _pumpAssessment(
      tester,
      viewportSize: const Size(414, 896),
      topInset: 47,
      bottomInset: 34,
      showQuestionNavigation: false,
      initialGrade: 5,
      examType: examTypeAssessment,
      questions: [
        ExamQuestion(
          questionText: 'Nhóm nào có nhiều quả táo hơn?',
          ttsText: 'Nhóm nào có nhiều quả táo hơn?',
          questionNumber: 1,
          options: [
            for (final id in ['Bank-z', 'b', 'C-1', 'd'])
              ExamAnswer(
                id: id,
                text: '',
                imageUrl: 'https://example.test/$id.png',
              ),
          ],
        ),
      ],
    );
    await tester.pumpAndSettle();
    final card = find.byType(AssessmentImageChoiceCard);
    expect(card, findsOneWidget);
    expect(find.byType(AssessmentImageMatchCard), findsNothing);
    expect(find.byType(AssessmentQuestionCard), findsNothing);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.byIcon(Icons.volume_up_rounded)),
      findsNothing,
    );
    final first = find.byKey(const ValueKey('image-choice-option-Bank-z'));
    final second = find.byKey(const ValueKey('image-choice-option-b'));
    final third = find.byKey(const ValueKey('image-choice-option-C-1'));
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
    expect(
      tester.getTopLeft(third).dy,
      greaterThan(tester.getTopLeft(first).dy),
    );
    expect(
      find.descendant(of: first, matching: find.text('A')),
      findsOneWidget,
    );
    final tile = tester.widget<Material>(
      find.descendant(of: first, matching: find.byType(Material)),
    );
    final tileContent = tester.widget<AnimatedContainer>(
      find.descendant(of: first, matching: find.byType(AnimatedContainer)),
    );
    final tileDecoration = tileContent.decoration! as BoxDecoration;
    expect(tile.color, AppThemeColors.light.elevatedSurface);
    expect(tileDecoration.boxShadow ?? const <BoxShadow>[], isEmpty);
    await tester.tap(second);
    await tester.pump();
    expect(tester.widget<AssessmentImageChoiceCard>(card).selectedOptionIds, {
      'b',
    });
    final next = find.widgetWithText(AssessmentBottomActionButton, 'TIẾP TỤC');
    expect(tester.widget<AssessmentBottomActionButton>(next).onTap, isNotNull);
    expect(tester.getBottomLeft(next).dy, 896 - 34 - 10);
    expect(tester.takeException(), isNull);
  });

  group('question narration', () {
    const channel = MethodChannel('flutter_tts');
    final calls = <MethodCall>[];
    const questions = <ExamQuestion>[
      ExamQuestion(
        questionText: 'Con hãy đếm số quả táo.',
        ttsText: 'Con hãy đếm số quả táo.',
        questionNumber: 1,
        options: [ExamAnswer(id: 'A', text: '2')],
        correctOptionIds: ['A'],
      ),
      ExamQuestion(
        questionText: 'Con hãy chọn hình tròn.',
        ttsText: 'Con hãy chọn hình tròn.',
        questionNumber: 2,
        options: [ExamAnswer(id: 'A', text: '1')],
      ),
    ];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return call.method == 'isLanguageAvailable' ? true : 1;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    for (final examType in [examTypeGrade, examTypeAssessment]) {
      testWidgets('muted $examType skips autoplay but allows manual replay', (
        tester,
      ) async {
        await const ExamQuestionAudioSettings().saveEnabled(false);
        await _pumpAssessment(tester, questions: questions, examType: examType);
        await tester.pumpAndSettle();
        expect(calls.where((c) => c.method == 'speak'), isEmpty);

        await tester.tap(find.byKey(const ValueKey('read-question')));
        await tester.pumpAndSettle();
        expect(calls.where((c) => c.method == 'speak'), hasLength(1));
        calls.clear();
        await tester.tap(find.byType(AssessmentAnswerButton).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(AssessmentBottomActionButton).last);
        await tester.pumpAndSettle();
        expect(find.text(questions.last.questionText), findsOneWidget);
        expect(calls.where((c) => c.method == 'speak'), isEmpty);
        await tester.tap(find.byKey(const ValueKey('read-question')));
        await tester.pumpAndSettle();
        expect(calls.where((c) => c.method == 'speak'), hasLength(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await const ExamQuestionAudioSettings().saveEnabled(true);
        calls.clear();
        await _pumpAssessment(tester, questions: questions, examType: examType);
        await tester.pumpAndSettle();
        expect(calls.where((c) => c.method == 'speak'), hasLength(1));
      });
    }

    for (final examType in [examTypeAssessment, examTypeGrade]) {
      testWidgets(
        '$examType header mutes this attempt and enables current narration',
        (tester) async {
          await const ExamQuestionAudioSettings().saveEnabled(true);
          await _pumpAssessment(
            tester,
            questions: questions,
            examType: examType,
          );
          await tester.pumpAndSettle();
          final toggle = find.byKey(const ValueKey('assessment-audio-toggle'));
          expect(toggle, findsOneWidget);
          expect(find.byIcon(Icons.help_outline_rounded), findsNothing);
          calls.clear();
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
          expect(calls.last.method, 'stop');
          expect(await const ExamQuestionAudioSettings().readEnabled(), isTrue);
          await tester.tap(find.byKey(const ValueKey('read-question')));
          await tester.pumpAndSettle();
          expect(calls.where((c) => c.method == 'speak'), hasLength(1));
          calls.clear();
          if (examType == examTypeGrade) {
            await tester.tap(find.byType(AssessmentAnswerButton).first);
            await tester.pumpAndSettle();
            await tester.tap(find.byType(AssessmentBottomActionButton).last);
          } else {
            tester
                .widget<AssessmentProgressSection>(
                  find.byType(AssessmentProgressSection),
                )
                .onQuestionSelected!(1);
          }
          await tester.pumpAndSettle();
          expect(calls.where((c) => c.method == 'speak'), isEmpty);
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
          expect(
            calls.where((c) => c.method == 'speak').single.arguments,
            questions.last.questionText,
          );
        },
      );
    }

    for (final examType in [examTypeAssessment, examTypeGrade]) {
      for (final ttsText in <String?>[null, '', '   ', 'Bốn cộng tám']) {
        testWidgets('$examType narration uses only tts_text: $ttsText', (
          tester,
        ) async {
          await _pumpAssessment(
            tester,
            initialGrade: 5,
            examType: examType,
            questions: [
              ExamQuestion(
                questionText: '4 + 8',
                ttsText: ttsText,
                questionNumber: 1,
                options: const [ExamAnswer(id: 'a', text: '12')],
              ),
            ],
          );
          await tester.pumpAndSettle();
          final enabled = ttsText?.trim().isNotEmpty ?? false;
          expect(find.text('4 + 8'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('read-question')),
            enabled ? findsOneWidget : findsNothing,
          );
          expect(
            calls.where((c) => c.method == 'speak').map((c) => c.arguments),
            enabled ? ['Bốn cộng tám'] : isEmpty,
          );
          if (enabled) {
            await tester.tap(find.byKey(const ValueKey('read-question')));
            await tester.pumpAndSettle();
            expect(
              calls.where((c) => c.method == 'speak').last.arguments,
              'Bốn cộng tám',
            );
          }
        });
      }
    }

    testWidgets('emoji question hides its speaker without starting narration', (
      tester,
    ) async {
      await _pumpAssessment(
        tester,
        questions: const [
          ExamQuestion(
            questionText: '😺😺😺😺😺 = ?',
            questionNumber: 1,
            options: [ExamAnswer(id: 'A', text: '5')],
          ),
        ],
      );
      await tester.pumpAndSettle();
      final speaker = find.byKey(const ValueKey('read-question'));
      expect(speaker, findsNothing);
      expect(calls.where((c) => c.method == 'speak'), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'auto reads once, supports replay, and reads a newly selected question',
      (tester) async {
        await _pumpAssessment(tester, questions: questions);
        await tester.pumpAndSettle();
        List<Object?> spoken() => calls
            .where((c) => c.method == 'speak')
            .map((c) => c.arguments)
            .toList();
        expect(spoken(), [questions.first.questionText]);
        expect(find.byKey(const ValueKey('read-question')), findsOneWidget);

        await tester.tap(find.byType(AssessmentAnswerButton).first);
        await tester.pumpAndSettle();
        expect(spoken(), [questions.first.questionText]);

        await tester.tap(find.byKey(const ValueKey('read-question')));
        await tester.pumpAndSettle();
        expect(spoken(), [
          questions.first.questionText,
          questions.first.questionText,
        ]);

        tester
            .widget<AssessmentProgressSection>(
              find.byType(AssessmentProgressSection),
            )
            .onQuestionSelected!(1);
        await tester.pumpAndSettle();
        expect(spoken().last, questions.last.questionText);
        expect(spoken(), hasLength(3));
        expect(tester.takeException(), isNull);
      },
    );

    for (final grades in <(int?, int?, bool)>[
      (2, 0, true),
      (2, 1, true),
      (1, null, true),
      (0, 1, true),
      (1, 2, true),
      (0, 2, true),
      (0, null, true),
      (2, null, true),
      (null, null, true),
    ]) {
      testWidgets(
        'paper ${grades.$1}, question ${grades.$2}: narration ${grades.$3}',
        (tester) async {
          await _pumpAssessment(
            tester,
            initialGrade: grades.$1,
            questions: [
              ExamQuestion(
                questionText: questions.first.questionText,
                ttsText: questions.first.ttsText,
                questionNumber: 1,
                questionGrade: grades.$2,
                options: questions.first.options,
              ),
            ],
          );
          await tester.pumpAndSettle();
          expect(
            calls.where((c) => c.method == 'speak'),
            hasLength(grades.$3 ? 1 : 0),
          );
          expect(
            find.byKey(const ValueKey('read-question')),
            grades.$3 ? findsOneWidget : findsNothing,
          );
        },
      );
    }

    for (final grade in List.generate(13, (index) => index)) {
      testWidgets('4 + 8 speech eligibility at question grade $grade', (
        tester,
      ) async {
        await const ExamQuestionAudioSettings().saveEnabled(true);
        await _pumpAssessment(
          tester,
          initialGrade: 0,
          questions: [
            ExamQuestion(
              questionText: '4 + 8',
              ttsText: '4 cộng 8',
              questionNumber: 7,
              questionGrade: grade,
              lang: 'vi',
              options: const [ExamAnswer(id: 'a', text: '12')],
            ),
          ],
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('read-question')), findsOneWidget);
        expect(
          calls.where((c) => c.method == 'speak').map((c) => c.arguments),
          ['4 cộng 8'],
        );
      });
    }

    testWidgets('background stops speech and returning allows manual replay', (
      tester,
    ) async {
      await _pumpAssessment(tester, questions: questions);
      await tester.pumpAndSettle();
      calls.clear();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(calls.last.method, 'stop');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(calls.where((c) => c.method == 'speak'), isEmpty);
      await tester.tap(find.byKey(const ValueKey('read-question')));
      await tester.pumpAndSettle();
      expect(calls.where((c) => c.method == 'speak'), hasLength(1));

      calls.clear();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(calls.last.method, 'stop');
    });

    testWidgets(
      'changing grade continues narration and returning reads again',
      (tester) async {
        await _pumpAssessment(
          tester,
          questions: [
            questions.first,
            ExamQuestion(
              questionText: questions.last.questionText,
              ttsText: questions.last.ttsText,
              questionNumber: 2,
              questionGrade: 2,
              options: questions.last.options,
            ),
          ],
        );
        await tester.pumpAndSettle();
        calls.clear();
        tester
            .widget<AssessmentProgressSection>(
              find.byType(AssessmentProgressSection),
            )
            .onQuestionSelected!(1);
        await tester.pumpAndSettle();
        expect(
          calls.where((c) => c.method == 'speak').single.arguments,
          questions.last.ttsText,
        );
        expect(find.byKey(const ValueKey('read-question')), findsOneWidget);
        tester
            .widget<AssessmentProgressSection>(
              find.byType(AssessmentProgressSection),
            )
            .onQuestionSelected!(0);
        await tester.pumpAndSettle();
        expect(calls.where((c) => c.method == 'speak'), hasLength(2));
      },
    );

    testWidgets('opening the exit dialog stops the current narration', (
      tester,
    ) async {
      await _pumpAssessment(
        tester,
        examType: examTypeAssessment,
        questions: questions,
      );
      await tester.pumpAndSettle();
      calls.clear();
      tester.widget<AssessmentHeader>(find.byType(AssessmentHeader)).onClose();
      await tester.pumpAndSettle();
      expect(calls.last.method, 'stop');
      expect(calls.where((c) => c.method == 'speak'), isEmpty);
    });

    testWidgets('missing voice keeps exam usable and explains failed replay', (
      tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => call.method == 'isLanguageAvailable' ? false : 1,
          );
      await _pumpAssessment(tester, questions: questions);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.byKey(const ValueKey('read-question')));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.byType(AssessmentAnswerButton), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
  for (final examType in <String>[
    examTypeAssessment,
    examTypeGrade,
    examTypePractice,
  ]) {
    testWidgets('$examType passes fraction rendering to question and answers', (
      tester,
    ) async {
      await _pumpAssessment(
        tester,
        examType: examType,
        questions: const <ExamQuestion>[
          ExamQuestion(
            questionText: r'Tính $\frac{1}{3} + \frac{1}{3}$',
            questionNumber: 1,
            questionTags: ['fraction'],
            options: <ExamAnswer>[
              ExamAnswer(id: 'A', text: r'\frac{1}{3}'),
              ExamAnswer(id: 'B', text: r'\frac{2}{3}'),
            ],

            correctOptionIds: ['B'],
          ),
        ],
      );
      expect(find.byType(Math), findsNWidgets(3));
      for (final math in tester.widgetList<Math>(find.byType(Math))) {
        expect(math.parseError, isNull);
      }
      await tester.tap(find.byType(AssessmentAnswerButton).last);
      await tester.pump();
      expect(
        tester
            .widget<AssessmentAnswerButton>(
              find.byType(AssessmentAnswerButton).last,
            )
            .selected,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('standard questions fit without vertical scrolling', (
    tester,
  ) async {
    await _pumpAssessment(tester);

    final mainScrollable = find.descendant(
      of: find.byKey(const ValueKey('question-content')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable &&
            widget.axisDirection == AxisDirection.down &&
            widget.physics is BouncingScrollPhysics,
      ),
    );
    expect(mainScrollable, findsOneWidget);
    final scrollable = tester.state<ScrollableState>(mainScrollable);
    expect(scrollable.position.maxScrollExtent, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom actions stay above Android navigation bar', (
    tester,
  ) async {
    const systemBottomInset = 48.0;
    await _pumpAssessment(tester, bottomInset: systemBottomInset);

    final bottomBar = find.byType(AssessmentBottomBar);
    expect(
      tester.getSize(bottomBar).height,
      AssessmentBottomBar.contentHeight + systemBottomInset,
    );

    final actionButtons = find.descendant(
      of: bottomBar,
      matching: find.byType(AssessmentBottomActionButton),
    );
    expect(actionButtons, findsNWidgets(2));
    final previousButton = tester.widget<AssessmentBottomActionButton>(
      actionButtons.first,
    );
    expect(previousButton.onTap, isNotNull);
    expect(previousButton.label, 'THOÁT');
    expect(previousButton.icon, Icons.logout_rounded);
    expect(previousButton.background, AppColors.red700);
    for (final element in actionButtons.evaluate()) {
      final button = find.byWidget(element.widget);
      expect(tester.getBottomLeft(button).dy, 844 - systemBottomInset - 10);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('first question exit button uses the header exit flow', (
    tester,
  ) async {
    await _pumpAssessment(tester, examType: examTypeAssessment);

    final bottomBar = find.byType(AssessmentBottomBar);
    final exitButton = find
        .descendant(
          of: bottomBar,
          matching: find.byType(AssessmentBottomActionButton),
        )
        .first;
    await tester.tap(exitButton);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('assessment-exit-dialog')),
      findsOneWidget,
    );
    expect(find.text('Thoát bài'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'assessment requires an answer and keeps the selected answer checked',
    (tester) async {
      await _pumpAssessment(tester, examType: examTypeAssessment);

      final continueButton = find.byType(AssessmentBottomActionButton).last;
      final firstAnswer = find.byType(AssessmentAnswerButton).first;
      expect(
        tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
        isNull,
      );

      await tester.tap(firstAnswer);
      await tester.pump();
      expect(
        tester.widget<AssessmentAnswerButton>(firstAnswer).selected,
        isTrue,
      );
      expect(
        tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
        isNotNull,
      );

      await tester.tap(firstAnswer);
      await tester.pump();
      expect(
        tester.widget<AssessmentAnswerButton>(firstAnswer).selected,
        isTrue,
      );
      expect(
        tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
        isNotNull,
      );
    },
  );

  testWidgets('practice header follows the app language', (tester) async {
    await _pumpAssessment(tester, examType: examTypePractice);

    final header = find.byType(AssessmentHeader);
    expect(
      find.descendant(of: header, matching: find.text('Luyện tập')),
      findsOneWidget,
    );

    final lingo = LingoScope.read(tester.element(header));
    final originalLanguage = AppLanguageState.current;
    addTearDown(() => AppLanguageState.current = originalLanguage);
    await lingo.setLanguage(AppLanguage.en);
    await tester.pump();

    expect(
      find.descendant(of: header, matching: find.text('Practice')),
      findsOneWidget,
    );
  });

  testWidgets('practice shows retry feedback until the correct answer', (
    tester,
  ) async {
    await _pumpAssessment(
      tester,
      questions: const <ExamQuestion>[
        ExamQuestion(
          questionText: '2 + 2 = ?',
          questionNumber: 1,
          options: <ExamAnswer>[
            ExamAnswer(id: 'A', text: '4'),
            ExamAnswer(id: 'B', text: '5'),
          ],

          correctOptionIds: ['A'],
        ),
        ExamQuestion(
          questionText: '3 + 3 = ?',
          questionNumber: 2,
          options: <ExamAnswer>[
            ExamAnswer(id: 'A', text: '6'),
            ExamAnswer(id: 'B', text: '7'),
          ],

          correctOptionIds: ['A'],
        ),
      ],
    );

    final continueButton = find.byType(AssessmentBottomActionButton).last;
    expect(
      tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
      isNull,
    );

    await tester.tap(find.byType(AssessmentAnswerButton).at(1));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('assessment-answer-feedback-incorrect')),
      findsOneWidget,
    );
    expect(
      tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
      isNotNull,
    );

    await tester.pump(const Duration(milliseconds: 700));
    expect(
      find.byKey(const ValueKey('assessment-answer-feedback-incorrect')),
      findsNothing,
    );
    final wrongAnswerAfterFeedback = tester.widget<AssessmentAnswerButton>(
      find.byType(AssessmentAnswerButton).at(1),
    );
    expect(wrongAnswerAfterFeedback.selected, isTrue);
    expect(wrongAnswerAfterFeedback.feedbackCorrect, isNull);

    await tester.tap(find.byType(AssessmentAnswerButton).first);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('assessment-answer-feedback-correct')),
      findsOneWidget,
    );
    expect(
      tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
      isNotNull,
    );

    await tester.pump(const Duration(milliseconds: 700));
    final correctAnswerAfterFeedback = tester.widget<AssessmentAnswerButton>(
      find.byType(AssessmentAnswerButton).first,
    );
    expect(correctAnswerAfterFeedback.selected, isTrue);
    expect(correctAnswerAfterFeedback.feedbackCorrect, isNull);

    await tester.tap(find.byType(AssessmentAnswerButton).at(1));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('assessment-answer-feedback-incorrect')),
      findsOneWidget,
    );
    expect(
      tester.widget<AssessmentBottomActionButton>(continueButton).onTap,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shows submit immediately after answering the last unanswered question',
    (tester) async {
      await _pumpAssessment(
        tester,
        questions: const <ExamQuestion>[
          ExamQuestion(
            questionText: '12 + 8 = ?',
            questionNumber: 1,
            options: <ExamAnswer>[
              ExamAnswer(id: 'A', text: '18'),
              ExamAnswer(id: 'B', text: '19'),
              ExamAnswer(id: 'C', text: '20'),
              ExamAnswer(id: 'D', text: '21'),
            ],
          ),
          ExamQuestion(
            questionText: '20 + 10 = ?',
            questionNumber: 2,
            options: <ExamAnswer>[
              ExamAnswer(id: 'A', text: '28'),
              ExamAnswer(id: 'B', text: '29'),
              ExamAnswer(id: 'C', text: '30'),
              ExamAnswer(id: 'D', text: '31'),
            ],
          ),
        ],
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AssessmentProgressSection),
          matching: find.text('2'),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('30'));
      await tester.pump();

      await tester.tap(
        find.descendant(
          of: find.byType(AssessmentProgressSection),
          matching: find.text('1'),
        ),
      );
      await tester.pump();
      expect(find.byIcon(Icons.check_rounded), findsNothing);

      await tester.tap(find.text('20'));
      await tester.pump();

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('keeps question navigation scroll offset after switching', (
    tester,
  ) async {
    final questions = List<ExamQuestion>.generate(
      10,
      (index) => ExamQuestion(
        questionText: '${index + 1} + 1 = ?',
        questionNumber: index + 1,
        options: const <ExamAnswer>[
          ExamAnswer(id: 'A', text: '1'),
          ExamAnswer(id: 'B', text: '2'),
          ExamAnswer(id: 'C', text: '3'),
          ExamAnswer(id: 'D', text: '4'),
        ],
      ),
    );
    await _pumpAssessment(tester, questions: questions);

    final navigation = find.byKey(
      const PageStorageKey<String>('assessment-question-navigation'),
    );
    await tester.drag(navigation, const Offset(-220, 0));
    await tester.pumpAndSettle();

    ScrollableState navigationState() => tester.state<ScrollableState>(
      find.descendant(
        of: navigation,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.right,
        ),
      ),
    );

    final offsetBeforeSwitch = navigationState().position.pixels;
    expect(offsetBeforeSwitch, greaterThan(0));

    await tester.tap(
      find.descendant(
        of: find.byType(AssessmentProgressSection),
        matching: find.text('7'),
      ),
    );
    await tester.pumpAndSettle();

    expect(navigationState().position.pixels, closeTo(offsetBeforeSwitch, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('can disable switching questions from the progress circles', (
    tester,
  ) async {
    await _pumpAssessment(
      tester,
      allowQuestionNavigation: false,
      questions: const <ExamQuestion>[
        ExamQuestion(
          questionText: 'First question',
          questionNumber: 1,
          options: <ExamAnswer>[
            ExamAnswer(id: 'A', text: '1'),
            ExamAnswer(id: 'B', text: '2'),
          ],
        ),
        ExamQuestion(
          questionText: 'Second question',
          questionNumber: 2,
          options: <ExamAnswer>[
            ExamAnswer(id: 'A', text: '3'),
            ExamAnswer(id: 'B', text: '4'),
          ],
        ),
      ],
    );

    await tester.tap(
      find.descendant(
        of: find.byType(AssessmentProgressSection),
        matching: find.text('2'),
      ),
      warnIfMissed: false,
    );
    await tester.pump();

    expect(find.text('First question'), findsOneWidget);
    expect(find.text('Second question'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('assessment exit dialog close keeps the attempt open', (
    tester,
  ) async {
    final service = _ExitStatusExamService();
    await _pumpAssessment(
      tester,
      examService: service,
      examType: examTypeAssessment,
    );

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('assessment-exit-dialog')),
      findsOneWidget,
    );
    expect(find.text('Thoát bài'), findsOneWidget);
    expect(find.text('Hủy'), findsOneWidget);
    final leaveText = find.descendant(
      of: find.byKey(const ValueKey('assessment-leave-active')),
      matching: find.text('Lưu'),
    );
    expect(leaveText, findsOneWidget);
    final cancelButtonRect = tester.getRect(
      find.byKey(const ValueKey('assessment-cancel-attempt')),
    );
    final leaveButtonRect = tester.getRect(
      find.byKey(const ValueKey('assessment-leave-active')),
    );
    expect(cancelButtonRect.top, leaveButtonRect.top);
    expect(cancelButtonRect.bottom, leaveButtonRect.bottom);
    expect(cancelButtonRect.height, 42);
    final cancelTextRect = tester.getRect(find.text('Hủy'));
    final leaveTextRect = tester.getRect(leaveText);
    expect(cancelTextRect.left, greaterThan(cancelButtonRect.left));
    expect(cancelTextRect.right, lessThan(cancelButtonRect.right));
    expect(leaveTextRect.left, greaterThan(leaveButtonRect.left));
    expect(leaveTextRect.right, lessThan(leaveButtonRect.right));

    await tester.tap(
      find.byKey(const ValueKey('assessment-exit-dialog-close')),
    );
    await tester.pumpAndSettle();

    expect(service.statusUpdates, isEmpty);
    expect(find.text('12 + 8 = ?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('canceling an assessment updates its status to CANCEL', (
    tester,
  ) async {
    final service = _ExitStatusExamService();
    await _pumpAssessment(
      tester,
      examService: service,
      examType: examTypeAssessment,
    );

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assessment-cancel-attempt')));
    await tester.pumpAndSettle();

    expect(service.events, <String>['status:CANCEL:7001']);
    expect(service.submittedAnswers, isNull);
    expect(service.statusUpdates, <(int, String)>[
      (7001, assessmentCanceledStatus),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving a new assessment does not call an API', (tester) async {
    final service = _ExitStatusExamService();
    await _pumpAssessment(
      tester,
      examService: service,
      examType: examTypeAssessment,
    );

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assessment-leave-active')));
    await tester.pumpAndSettle();

    expect(service.events, isEmpty);
    expect(service.submittedAnswers, isNull);
    expect(service.statusUpdates, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving a resumed active assessment does not call an API', (
    tester,
  ) async {
    final service = _ExitStatusExamService();
    await _pumpAssessment(
      tester,
      examService: service,
      examType: examTypeAssessment,
      isResumedAssessment: true,
    );

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assessment-leave-active')));
    await tester.pumpAndSettle();

    expect(service.events, isEmpty);
    expect(service.submittedAnswers, isNull);
    expect(service.statusUpdates, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('canceling a resumed assessment only updates CANCEL', (
    tester,
  ) async {
    final service = _ExitStatusExamService();
    await _pumpAssessment(
      tester,
      examService: service,
      examType: examTypeAssessment,
      isResumedAssessment: true,
    );

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assessment-cancel-attempt')));
    await tester.pumpAndSettle();

    expect(service.events, <String>['status:CANCEL:7001']);
    expect(service.submittedAnswers, isNull);
    expect(service.statusUpdates, <(int, String)>[
      (7001, assessmentCanceledStatus),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'canceling without a session id still calls mark with a null session id',
    (tester) async {
      final service = _ExitStatusExamService();
      await _pumpAssessment(
        tester,
        examService: service,
        examType: examTypeAssessment,
        initialUserExamId: null,
      );

      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('assessment-cancel-attempt')));
      await tester.pumpAndSettle();

      expect(service.events, <String>['status:CANCEL:null']);
      expect(service.submittedAnswers, isNull);
      expect(service.statusUpdates, isEmpty);
      expect(
        find.byKey(const ValueKey('assessment-exit-dialog')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('assessment-exit-dialog-error')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('canceling with a session id calls mark directly', (
    tester,
  ) async {
    final service = _ExitStatusExamService();
    await _pumpAssessment(
      tester,
      examService: service,
      examType: examTypeAssessment,
      profileId: 21,
    );

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assessment-cancel-attempt')));
    await tester.pumpAndSettle();

    expect(service.events, <String>['status:CANCEL:7001']);
    expect(service.markProfileId, 21);
    expect(service.submittedAnswers, isNull);
    expect(find.byKey(const ValueKey('assessment-exit-dialog')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed cancel keeps the dialog open and allows retry', (
    tester,
  ) async {
    final service = _ExitStatusExamService()
      ..markError = const ExamException('Cancel failed');
    await _pumpAssessment(
      tester,
      examService: service,
      examType: examTypeAssessment,
    );

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assessment-cancel-attempt')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('assessment-exit-dialog')),
      findsOneWidget,
    );
    expect(find.text('Cancel failed'), findsOneWidget);

    service.markError = null;
    await tester.tap(find.byKey(const ValueKey('assessment-cancel-attempt')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('assessment-exit-dialog')), findsNothing);
    expect(service.statusUpdates, <(int, String)>[(7001, 'CANCEL')]);
    expect(service.submittedAnswers, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'grade 5 assessment submits after confirming the sixth correct answer',
    (tester) async {
      final service = _PendingSubmitExamService();
      final questions = List<ExamQuestion>.generate(
        10,
        (index) => ExamQuestion(
          questionText: 'Question ${index + 1}',
          questionNumber: index + 1,
          options: const <ExamAnswer>[
            ExamAnswer(id: 'A', text: 'Correct'),
            ExamAnswer(id: 'B', text: 'Incorrect'),
          ],

          correctOptionIds: ['A'],
        ),
      );
      await _pumpAssessment(
        tester,
        questions: questions,
        examService: service,
        initialGrade: 5,
        examType: examTypeAssessment,
      );

      for (var index = 0; index < assessmentCorrectAnswerTarget; index++) {
        await tester.tap(find.byType(AssessmentAnswerButton).first);
        await tester.pump();
        if (index < assessmentCorrectAnswerTarget - 1) {
          await tester.tap(find.byType(AssessmentBottomActionButton).last);
          await tester.pump();
        }
      }

      expect(service.submitCalls, 0);

      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();

      expect(service.submitCalls, 1);
      expect(
        service.submittedAnswers,
        hasLength(assessmentCorrectAnswerTarget),
      );
      expect(
        service.submittedAnswers!.map((answer) => answer.questionNumber),
        orderedEquals(<int>[1, 2, 3, 4, 5, 6]),
      );
      expect(find.byKey(const ValueKey('submit-loader')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'assessment keeps Continue on the last question and submits when pressed',
    (tester) async {
      final service = _PendingSubmitExamService();
      const correctIndexes = <int>{0, 1, 3, 4, 6};
      await _pumpAssessment(
        tester,
        questions: _setQuestions('Final set'),
        examService: service,
        initialGrade: 2,
        examType: examTypeAssessment,
      );

      for (var index = 0; index < 10; index++) {
        await tester.tap(
          find
              .byType(AssessmentAnswerButton)
              .at(correctIndexes.contains(index) ? 0 : 1),
        );
        await tester.pump();
        if (index < 9) {
          await tester.tap(find.byType(AssessmentBottomActionButton).last);
          await tester.pump();
        }
      }

      expect(service.submitCalls, 0);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);

      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();

      expect(service.submitCalls, 1);
      expect(service.submittedAnswers, hasLength(10));
      expect(find.byKey(const ValueKey('submit-loader')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'completed assessment review loads the entire journey by user exam id',
    (tester) async {
      final service = _CompletedJourneyReviewExamService();
      await _pumpAssessment(
        tester,
        questions: _setQuestions('Completed set'),
        examService: service,
        initialGrade: 5,
        examType: examTypeAssessment,
        profileId: 21,
      );

      for (var index = 0; index < assessmentCorrectAnswerTarget; index++) {
        await tester.tap(find.byType(AssessmentAnswerButton).first);
        await tester.pump();
        if (index < assessmentCorrectAnswerTarget - 1) {
          await tester.tap(find.byType(AssessmentBottomActionButton).last);
          await tester.pump();
        }
      }

      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pumpAndSettle();

      expect(service.completedUserExamId, 91001);
      expect(service.completedProfileId, 21);
      expect(service.completedStatus, 'COMPLETE');
      expect(service.events, <String>['submit', 'status:COMPLETE']);

      await tester.tap(find.byKey(const ValueKey('placement-view-details')));
      await tester.pumpAndSettle();

      expect(service.requestedDetailId, 91001);
      expect(service.requestedUserExamId, 91001);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'five wrong answers show stepping stones while preparing a lower grade',
    (tester) async {
      final service = _PendingGenerateExamService();
      await _pumpAssessment(
        tester,
        questions: _setQuestions('Early fail'),
        examService: service,
        initialGrade: 2,
        examType: examTypeAssessment,
      );

      for (var index = 0; index < 5; index++) {
        await tester.tap(find.byType(AssessmentAnswerButton).at(1));
        await tester.pump();
        if (index < 4) {
          await tester.tap(find.byType(AssessmentBottomActionButton).last);
          await tester.pump();
        }
      }

      expect(service.submitCalls, 0);
      expect(service.generateCalls, 0);

      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();

      expect(service.submitCalls, 1);
      expect(service.submittedAnswers, hasLength(5));
      expect(service.generateCalls, 1);
      expect(service.requestedGradeLabels, <String?>['Lớp 1']);
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(AssessmentSetTransitionLoader), findsOneWidget);
      expect(
        find.byKey(const ValueKey('set-transition-stepping-stones')),
        findsOneWidget,
      );
      expect(
        find.text('One step at a time.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('You’ve got this.'), findsOneWidget);
      _expectEmbeddedSetTransition(tester);
      expect(
        find.byKey(const ValueKey('assessment-question-skeleton')),
        findsNothing,
      );

      service.completeNextSet(grade: 1, setName: 'Recovery');
      await tester.pumpAndSettle();

      expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
      expect(find.text('Recovery - Question 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shows the trophy while preparing a higher grade then opens question seven',
    (tester) async {
      final service = _PendingGenerateExamService();
      await _pumpAssessment(
        tester,
        questions: _setQuestions('Set 1'),
        examService: service,
        examType: examTypeAssessment,
      );

      for (var index = 0; index < 5; index++) {
        await tester.tap(find.byType(AssessmentAnswerButton).first);
        await tester.pump();
        if (index < 4) {
          await tester.tap(find.byType(AssessmentBottomActionButton).last);
          await tester.pump();
        }
      }

      expect(service.generateCalls, 0);
      expect(service.requestedGradeLabels, isEmpty);
      expect(find.text('Set 1 - Question 5'), findsOneWidget);
      expect(find.byKey(const ValueKey('question-loader')), findsNothing);

      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();
      expect(find.text('Set 1 - Question 6'), findsOneWidget);

      await tester.tap(find.byType(AssessmentAnswerButton).first);
      await tester.pump();

      expect(find.text('Set 1 - Question 6'), findsOneWidget);
      expect(find.byKey(const ValueKey('question-loader')), findsNothing);

      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(service.generateCalls, 1);
      expect(service.requestedGradeLabels, <String?>['Lớp 2']);
      expect(service.submitCalls, 1);
      expect(service.submittedAnswers, hasLength(6));
      expect(
        find.byKey(const ValueKey('assessment-question-skeleton')),
        findsNothing,
      );
      expect(find.byType(AssessmentSetTransitionLoader), findsOneWidget);
      expect(find.byKey(const ValueKey('grade-up-trophy')), findsOneWidget);
      expect(
        find.text('You are doing good', findRichText: true),
        findsOneWidget,
      );
      _expectEmbeddedSetTransition(tester);
      expect(find.text('Set 1 - Question 6'), findsNothing);
      expect(find.byKey(const ValueKey('question-loader')), findsNothing);
      expect(find.byType(AssessmentBottomBar), findsNothing);

      service.completeNextSet();
      await tester.pumpAndSettle();

      expect(find.text('Set 2 - Question 1'), findsOneWidget);
      expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
      expect(find.byType(AssessmentBottomBar), findsOneWidget);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppThemeColors.light.surface,
      );
      final questionLabel = tester.widget<Text>(
        find.byKey(const ValueKey('assessment-question-label')),
      );
      expect(questionLabel.data, contains('7'));
      expect(find.byKey(const ValueKey('question-loader')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('one-grade upgrade shows the sprout while loading', (
    tester,
  ) async {
    final service = _PendingGenerateExamService();
    await _pumpAssessment(
      tester,
      questions: _setQuestions('Set 1'),
      examService: service,
      initialGrade: 2,
      examType: examTypeAssessment,
    );
    for (var index = 0; index < 10; index++) {
      await tester.tap(
        find.byType(AssessmentAnswerButton).at(index == 0 ? 1 : 0),
      );
      await tester.pump();
      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 350));
    expect(service.requestedGradeLabels, <String?>['Lớp 3']);
    expect(find.byType(AssessmentSetTransitionLoader), findsOneWidget);
    expect(find.byKey(const ValueKey('set-transition-sprout')), findsOneWidget);
    expect(
      find.text('Every try helps you grow.', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Let’s keep going.'), findsOneWidget);
    expect(find.byKey(const ValueKey('grade-up-trophy')), findsNothing);
    _expectEmbeddedSetTransition(tester);
    service.completeNextSet(grade: 3);
    await tester.pumpAndSettle();
    expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
    expect(find.text('Set 2 - Question 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'same-grade recovery shows the puzzle and then opens the next set',
    (tester) async {
      final service = _PendingGenerateExamService();
      await _pumpAssessment(
        tester,
        questions: _setQuestions('Set 1'),
        examService: service,
        examType: examTypeAssessment,
      );
      for (var index = 0; index < 5; index++) {
        await tester.tap(find.byType(AssessmentAnswerButton).at(1));
        await tester.pump();
        await tester.tap(find.byType(AssessmentBottomActionButton).last);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 350));
      expect(service.requestedGradeLabels, <String?>['Mẫu giáo']);
      expect(
        find.byKey(const ValueKey('set-transition-puzzle')),
        findsOneWidget,
      );
      expect(
        find.text('That was a bit tricky, right?', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Let’s try another one.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('assessment-question-skeleton')),
        findsNothing,
      );
      _expectEmbeddedSetTransition(tester);
      service.completeNextSet(grade: 0);
      await tester.pumpAndSettle();
      expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
      expect(find.text('Set 2 - Question 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('upgrade capped at grade five uses the one-grade sprout', (
    tester,
  ) async {
    final service = _PendingGenerateExamService();
    await _pumpAssessment(
      tester,
      questions: _setQuestions('Set 1'),
      examService: service,
      initialGrade: 4,
      examType: examTypeAssessment,
    );
    for (var index = 0; index < 6; index++) {
      await tester.tap(find.byType(AssessmentAnswerButton).first);
      await tester.pump();
      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 350));
    expect(service.requestedGradeLabels, <String?>['Lớp 5']);
    expect(find.byKey(const ValueKey('set-transition-sprout')), findsOneWidget);
    expect(find.byKey(const ValueKey('grade-up-trophy')), findsNothing);
    service.completeNextSet(grade: 5);
    await tester.pumpAndSettle();
    expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
    expect(find.text('Set 2 - Question 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed upgrade leaves the trophy and retry restores it', (
    tester,
  ) async {
    final service = _PendingGenerateExamService();
    await _pumpAssessment(
      tester,
      questions: _setQuestions('Set 1'),
      examService: service,
      examType: examTypeAssessment,
    );
    for (var index = 0; index < 6; index++) {
      await tester.tap(find.byType(AssessmentAnswerButton).first);
      await tester.pump();
      await tester.tap(find.byType(AssessmentBottomActionButton).last);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AssessmentSetTransitionLoader), findsOneWidget);
    service.failNextSet();
    await tester.pumpAndSettle();
    expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
    expect(find.text('Could not prepare next set'), findsOneWidget);

    await tester.tap(find.byType(AssessmentBottomActionButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AssessmentSetTransitionLoader), findsOneWidget);
    expect(service.submitCalls, 1);
    expect(service.generateCalls, 2);
    service.completeNextSet();
    await tester.pumpAndSettle();
    expect(find.byType(AssessmentSetTransitionLoader), findsNothing);
    expect(find.text('Set 2 - Question 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _expectEmbeddedSetTransition(WidgetTester tester) {
  final loader = find.byType(AssessmentSetTransitionLoader);
  final progress = find.byType(AssessmentProgressSection);
  final bottomBar = find.byType(AssessmentBottomBar);
  expect(find.byType(AssessmentHeader), findsOneWidget);
  expect(progress, findsOneWidget);
  expect(bottomBar, findsNothing);
  expect(find.byType(AssessmentBottomActionButton), findsNothing);
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('question-content')),
      matching: loader,
    ),
    findsOneWidget,
  );
  expect(
    tester.getTopLeft(loader).dy,
    greaterThanOrEqualTo(tester.getBottomLeft(progress).dy),
  );
  expect(
    tester.getBottomLeft(loader).dy,
    closeTo(tester.view.physicalSize.height - 14, 0.01),
  );
  final art = find.descendant(of: loader, matching: find.byType(CustomPaint));
  final message = find.byKey(const ValueKey('set-transition-message'));
  final contentCenterY =
      (tester.getTopLeft(art).dy + tester.getBottomLeft(message).dy) / 2;
  expect(contentCenterY, closeTo(tester.getCenter(loader).dy, 10));
  expect(find.byType(AssessmentAnswerButton), findsNothing);
  expect(
    tester.widget<AssessmentProgressSection>(progress).onQuestionSelected,
    isNull,
  );
  expect(
    tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
    AppThemeColors.light.surface,
  );
  final background = tester.widget<ColoredBox>(
    find.descendant(of: loader, matching: find.byType(ColoredBox)),
  );
  expect(background.color, const Color(0xFFF2F2F2));
}

List<ExamQuestion> _setQuestions(String setName) {
  return List<ExamQuestion>.generate(
    10,
    (index) => ExamQuestion(
      questionText: '$setName - Question ${index + 1}',
      questionNumber: index + 1,
      options: const <ExamAnswer>[
        ExamAnswer(id: 'A', text: 'Correct'),
        ExamAnswer(id: 'B', text: 'Incorrect'),
      ],

      correctOptionIds: ['A'],
    ),
  );
}

Future<void> _pumpAssessment(
  WidgetTester tester, {
  Size viewportSize = const Size(430, 844),
  double topInset = 0,
  double bottomInset = 0,
  List<ExamQuestion>? questions,
  bool allowQuestionNavigation = true,
  bool showQuestionNavigation = true,
  ExamService? examService,
  int? initialGrade = 0,
  String examType = examTypePractice,
  int? initialUserExamId = 7001,
  bool isResumedAssessment = false,
  int? profileId,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final lingo = LingoProvider();
  addTearDown(lingo.dispose);

  await tester.pumpWidget(
    LingoScope(
      lingo: lingo,
      child: MaterialApp(
        theme: ThemeData(
          extensions: const <ThemeExtension<dynamic>>[AppThemeColors.light],
        ),
        home: MediaQuery(
          data: MediaQueryData(
            size: viewportSize,
            padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
            viewPadding: EdgeInsets.only(top: topInset, bottom: bottomInset),
          ),
          child: ExamAttemptScreen(
            examService: examService ?? _UnusedExamService(),
            examType: examType,
            profileId: profileId,
            isResumedAssessment: isResumedAssessment,
            allowQuestionNavigation: allowQuestionNavigation,
            showQuestionNavigation: showQuestionNavigation,
            initialExam: GeneratedExam(
              id: 1,
              examId: 1,
              aiExamId: 7,
              userExamId: initialUserExamId,
              examType: examType,
              grade: initialGrade,
              questions:
                  questions ??
                  const <ExamQuestion>[
                    ExamQuestion(
                      questionText: '12 + 8 = ?',
                      questionNumber: 1,
                      options: <ExamAnswer>[
                        ExamAnswer(id: 'A', text: '18'),
                        ExamAnswer(id: 'B', text: '19'),
                        ExamAnswer(id: 'C', text: '20'),
                        ExamAnswer(id: 'D', text: '21'),
                      ],
                    ),
                  ],
            ),
          ),
        ),
      ),
    ),
  );

  await tester.pump();
}

class _PendingSubmitExamService implements ExamService {
  final Completer<GeneratedExam> _submitCompleter = Completer<GeneratedExam>();
  int submitCalls = 0;
  List<SubmitExamAnswer>? submittedAnswers;

  @override
  Future<GeneratedExam> submitExam({
    required int examId,
    required List<SubmitExamAnswer> answers,
    int? profileId,
  }) {
    submitCalls++;
    submittedAnswers = List<SubmitExamAnswer>.from(answers);
    return _submitCompleter.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ExitStatusExamService implements ExamService {
  final List<(int, String)> statusUpdates = <(int, String)>[];
  final List<String> events = <String>[];
  List<SubmitExamAnswer>? submittedAnswers;
  int? markProfileId;
  ExamException? markError;

  @override
  Future<GeneratedExam> submitExam({
    required int examId,
    required List<SubmitExamAnswer> answers,
    int? profileId,
  }) async {
    events.add('submit:$examId');
    submittedAnswers = List<SubmitExamAnswer>.from(answers);
    return const GeneratedExam(
      examId: 1,
      userExamId: 9001,
      examType: examTypeAssessment,
      questions: <ExamQuestion>[],
    );
  }

  @override
  Future<void> updateUserExamStatus({
    int? userExamId,
    required String status,
    int? profileId,
    bool? esessFlag,
  }) async {
    events.add('status:$status:$userExamId');
    markProfileId = profileId;
    if (markError case final error?) {
      throw error;
    }
    if (userExamId != null) statusUpdates.add((userExamId, status));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CompletedJourneyReviewExamService implements ExamService {
  int? requestedDetailId;
  int? requestedUserExamId;
  int? completedUserExamId;
  int? completedProfileId;
  String? completedStatus;
  final List<String> events = <String>[];

  @override
  Future<GeneratedExam> submitExam({
    required int examId,
    required List<SubmitExamAnswer> answers,
    int? profileId,
  }) async {
    events.add('submit');
    return GeneratedExam(
      examId: examId,
      userAiExamId: examId,
      userExamId: 91001,
      profileId: profileId,
      examType: examTypeAssessment,
      examStatus: 'SUBMITTED',
      questions: const <ExamQuestion>[],
    );
  }

  @override
  Future<void> updateUserExamStatus({
    int? userExamId,
    required String status,
    int? profileId,
    bool? esessFlag,
  }) async {
    events.add('status:$status');
    completedUserExamId = userExamId;
    completedProfileId = profileId;
    completedStatus = status;
  }

  @override
  Future<GeneratedExam> getExamDetail(
    int detailId, {
    int? profileId,
    int? userExamId,
    String examType = examTypeAssessment,
  }) async {
    requestedDetailId = detailId;
    requestedUserExamId = userExamId;
    return GeneratedExam(
      userExamId: userExamId,
      grade: 5,
      practiceWeakTopics: const <ExamPracticeTopic>[
        ExamPracticeTopic(topic: 'Phép trừ có nhớ', answered: 3, wrong: 2),
        ExamPracticeTopic(topic: 'Toán đố', answered: 2, wrong: 1),
      ],
      grading: const ExamGrading(correctNumber: 6, totalQuestions: 6),
      answers: List<SubmitExamAnswer>.generate(
        6,
        (index) =>
            SubmitExamAnswer(questionNumber: index + 1, optionIds: ['A']),
      ),
      questions: _setQuestions('Journey').take(6).toList(growable: false),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingGenerateExamService implements ExamService {
  Completer<GeneratedExam> _nextSetCompleter = Completer<GeneratedExam>();
  int generateCalls = 0;
  int submitCalls = 0;
  List<SubmitExamAnswer>? submittedAnswers;
  final List<String?> requestedGradeLabels = <String?>[];

  void failNextSet() {
    _nextSetCompleter.completeError(
      const ExamException('Could not prepare next set'),
    );
    _nextSetCompleter = Completer<GeneratedExam>();
  }

  void completeNextSet({
    int grade = 2,
    String setName = 'Set 2',
    List<ExamQuestion>? questions,
  }) {
    _nextSetCompleter.complete(
      GeneratedExam(
        examId: 2,
        examType: examTypeAssessment,
        grade: grade,
        questions: questions ?? _setQuestions(setName),
      ),
    );
  }

  @override
  Future<GeneratedExam> generateAssessmentExam({
    String examType = examTypeAssessment,
    String? gradeLabel,
    int? level,
    int? profileId,
    int? userExamId,
  }) {
    generateCalls++;
    requestedGradeLabels.add(gradeLabel);
    return _nextSetCompleter.future;
  }

  @override
  Future<GeneratedExam> submitExam({
    required int examId,
    required List<SubmitExamAnswer> answers,
    int? profileId,
  }) async {
    submitCalls++;
    submittedAnswers = List<SubmitExamAnswer>.from(answers);
    return GeneratedExam(
      examId: examId,
      examType: examTypeAssessment,
      examStatus: 'SUBMITTED',
      questions: const <ExamQuestion>[],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingQuestionImageProvider
    extends ImageProvider<_PendingQuestionImageProvider> {
  final completer = _PendingQuestionImageCompleter();
  @override
  Future<_PendingQuestionImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) => SynchronousFuture(this);
  @override
  ImageStreamCompleter loadImage(
    _PendingQuestionImageProvider key,
    ImageDecoderCallback decode,
  ) => completer;
}

class _PendingQuestionImageCompleter extends ImageStreamCompleter {
  void emit(ui.Image image) => setImage(ImageInfo(image: image.clone()));
}
