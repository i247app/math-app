import 'package:numi/core/localization/app_keys.dart';
import 'package:numi/core/localization/app_strings.dart';
import 'package:numi/core/network/network_client.dart';
import 'package:numi/features/games/models/star_game.dart';

class StarGameApi {
  const StarGameApi({required this.profileId, required this._client});

  final int profileId;
  final NetworkClient _client;

  Future<StarGameSession> start(StarGameLevel level) async {
    final payload = await _post('/games/start', {
      'profile_id': profileId,
      'grade': level.apiGrade,
      'level': level.apiLevel,
      'num_questions': starGameQuestionCount,
    });
    return StarGameSession._fromJson(payload);
  }

  Future<int> submit(StarGameSession session, List<String> optionIds) async {
    final payload = await _post('/games/submit', {
      'profile_id': profileId,
      'gsess_id': session._id,
      'answers': session._answers(optionIds),
    });
    return _readCorrectCount(payload, session._questions.length);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final json = await _client.postJson(path, body);
    NetworkClient.throwForApiStatus(json);
    return _object(json['data']) ?? json;
  }
}

class StarGameSession {
  StarGameSession._(this._id, this._questions)
    : questions = List.unmodifiable(_questions.map((item) => item.question));

  final Object _id;
  final List<_SessionQuestion> _questions;
  final List<StarGameQuestion> questions;

  factory StarGameSession._fromJson(Map<String, dynamic> json) {
    final session = _object(json['game_session']);
    final id = session?['gsess_id'] ?? json['gsess_id'];
    final rawQuestions =
        session?['questions'] ??
        _object(json['game'])?['questions'] ??
        json['questions'];
    if (!((id is int && id > 0) || (id is String && id.trim().isNotEmpty)) ||
        rawQuestions is! List ||
        rawQuestions.length != starGameQuestionCount) {
      throw _invalidResponse();
    }
    final questions = rawQuestions.map(_readQuestion).toList(growable: false);
    if (questions.map((item) => item.number).toSet().length !=
        questions.length) {
      throw _invalidResponse();
    }
    return StarGameSession._(id!, questions);
  }

  List<Map<String, Object>> _answers(List<String> optionIds) {
    if (optionIds.length != _questions.length) throw _invalidResponse();
    return [
      for (final (index, item) in _questions.indexed)
        {
          'question_number': item.number,
          'option_ids': [
            item.question.options.any((option) => option.id == optionIds[index])
                ? optionIds[index]
                : (throw _invalidResponse()),
          ],
        },
    ];
  }
}

typedef _SessionQuestion = ({int number, StarGameQuestion question});

_SessionQuestion _readQuestion(Object? value) {
  final json = _object(value);
  final number = json?['question_number'];
  final text = json?['question_text'];
  final kind = json?['question_kind'];
  final rawOptions = json?['options'];
  if (number is! int ||
      number < 1 ||
      text is! String ||
      text.trim().isEmpty ||
      (kind != null && kind != 'SINGLE_CHOICE') ||
      rawOptions is! List ||
      rawOptions.length != 4) {
    throw _invalidResponse();
  }

  final options = <StarGameOption>[];
  final optionIds = <String>{};
  for (final item in rawOptions) {
    final option = _object(item);
    final id = option?['id'];
    final label = option?['text'];
    final choice = label is num ? label.toString() : label;
    if (id is! String ||
        id.trim().isEmpty ||
        choice is! String ||
        choice.trim().isEmpty ||
        !optionIds.add(id)) {
      throw _invalidResponse();
    }
    options.add(StarGameOption(id: id, text: choice.trim()));
  }

  final correctIds = _object(json?['correct_answer'])?['option_ids'];
  final correctId = correctIds is List && correctIds.length == 1
      ? correctIds.single
      : null;
  return (
    number: number,
    question: StarGameQuestion(
      text: text.trim(),
      options: List.unmodifiable(options),
      correctOptionId: correctId is String && optionIds.contains(correctId)
          ? correctId
          : null,
    ),
  );
}

int _readCorrectCount(Map<String, dynamic> json, int total) {
  final result = _object(json['result']) ?? json;
  final count = _integer(result['correct_number']);
  if (count == null || count < 0 || count > total) throw _invalidResponse();
  return count;
}

int? _integer(Object? value) => switch (value) {
  final int number => number,
  final String text => int.tryParse(text.trim(), radix: 10),
  _ => null,
};

Map<String, dynamic>? _object(Object? value) =>
    value is Map<String, dynamic> ? value : null;

NetworkException _invalidResponse() =>
    NetworkException(AppStrings.current(AppKeys.invalidServerResponse));
