import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weedguard/features/chat/data/weedguard_chat_service.dart';
import 'package:weedguard/features/chat/models/chat_message_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WeedGuardChatService HTTP 200 OK & Model Fallback Cascade', () {
    test('returns response when primary model responds with HTTP 200 OK', () async {
      final calledModels = <String>[];
      final mockClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        calledModels.add(body['model'] as String);
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'Hand pull Parthenium before flowering.'}
              }
            ]
          }),
          200,
        );
      });

      final reply = await WeedGuardChatService.sendMessage(
        history: const [],
        userMessage: 'How to remove Parthenium?',
        languageCode: 'en',
        client: mockClient,
      );

      expect(calledModels, ['qwen/qwen3.8-27b']);
      expect(reply, contains('Parthenium'));
    });

    test('falls back to next model when primary returns HTTP 429', () async {
      final calledModels = <String>[];
      final mockClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final model = body['model'] as String;
        calledModels.add(model);
        if (model == 'qwen/qwen3.8-27b') {
          return http.Response('{"error": "rate_limit"}', 429);
        }
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'Use Pendimethalin within 48 hours of sowing.'}
              }
            ]
          }),
          200,
        );
      });

      final reply = await WeedGuardChatService.sendMessage(
        history: const [],
        userMessage: 'Best pre-emergent herbicide?',
        languageCode: 'en',
        client: mockClient,
      );

      expect(calledModels, ['qwen/qwen3.8-27b', 'llama-3.3-70b-versatile']);
      expect(reply, contains('Pendimethalin'));
    });

    test('throws Exception when all models fail without HTTP 200 OK', () async {
      final calledModels = <String>[];
      final mockClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        calledModels.add(body['model'] as String);
        return http.Response('{"error": "unavailable"}', 503);
      });

      await expectLater(
        () => WeedGuardChatService.sendMessage(
          history: const [],
          userMessage: 'Any weed advice?',
          languageCode: 'en',
          client: mockClient,
        ),
        throwsA(isA<Exception>()),
      );

      expect(calledModels.length, 8);
      expect(calledModels.first, 'qwen/qwen3.8-27b');
      expect(calledModels.last, 'llama-3.1-8b-instant');
    });
  });

  group('WeedGuardChatService SSE Voice Streaming', () {
    test('streams complete sentences incrementally and strips <think> blocks', () async {
      final mockClient = MockClient.streaming((request, bodyStream) async {
        await bodyStream.drain<void>();
        final sseChunks = [
          'data: ${jsonEncode({'choices': [{'delta': {'content': '<think>internal reasoning</think>'}}]})}\n\n',
          'data: ${jsonEncode({'choices': [{'delta': {'content': 'Pull weeds early before '}}]})}\n\n',
          'data: ${jsonEncode({'choices': [{'delta': {'content': 'they drop seeds. '}}]})}\n\n',
          'data: ${jsonEncode({'choices': [{'delta': {'content': 'Use straw mulch between crop rows.'}}]})}\n\n',
          'data: [DONE]\n\n',
        ];
        final controller = StreamController<List<int>>();
        Future.microtask(() async {
          for (final chunk in sseChunks) {
            controller.add(utf8.encode(chunk));
          }
          await controller.close();
        });
        return http.StreamedResponse(controller.stream, 200);
      });

      final sentences = await WeedGuardChatService.streamVoiceMessage(
        history: const [],
        userMessage: 'How to stop weeds?',
        languageCode: 'en',
        client: mockClient,
      ).toList();

      expect(sentences.length, 2);
      expect(sentences[0], 'Pull weeds early before they drop seeds.');
      expect(sentences[1], 'Use straw mulch between crop rows.');
    });

    test('SSE stream falls back to next model on HTTP 429', () async {
      final calledModels = <String>[];
      final mockClient = MockClient.streaming((request, bodyStream) async {
        final reqBytes = await bodyStream.fold<List<int>>([], (a, b) => a..addAll(b));
        final body = jsonDecode(utf8.decode(reqBytes)) as Map<String, dynamic>;
        final model = body['model'] as String;
        calledModels.add(model);

        if (model == 'qwen/qwen3.8-27b') {
          return http.StreamedResponse(Stream.value(utf8.encode('rate limit')), 429);
        }

        final sse = 'data: ${jsonEncode({'choices': [{'delta': {'content': 'Wear gloves while spraying.'}}]})}\n\ndata: [DONE]\n\n';
        return http.StreamedResponse(Stream.value(utf8.encode(sse)), 200);
      });

      final sentences = await WeedGuardChatService.streamVoiceMessage(
        history: const [],
        userMessage: 'Any safety tip?',
        languageCode: 'en',
        client: mockClient,
      ).toList();

      expect(calledModels, ['qwen/qwen3.8-27b', 'llama-3.3-70b-versatile']);
      expect(sentences, ['Wear gloves while spraying.']);
    });
  });

  group('WeedGuardChatService.cleanAiResponse & ChatMessage serialization', () {
    test('cleanAiResponse strips think tags, triple asterisks, and caps bullets to 3', () {
      const raw = '''
<think>hidden thought</think>
Hello! Here is a guide:
***
• **First:** Point one.
• **Second:** Point two.
• **Third:** Point three.
• **Fourth:** Should be trimmed.
''';
      final cleaned = WeedGuardChatService.cleanAiResponse(raw, isFirstMessage: false);
      expect(cleaned, isNot(contains('<think>')));
      expect(cleaned, isNot(contains('***')));
      expect(cleaned, isNot(contains('Point four')));
      expect(cleaned, isNot(contains('Should be trimmed')));
    });

    test('ChatMessage.toJson preserves attachment metadata', () {
      final msg = ChatMessage(
        id: 'u1',
        text: 'Check this PDF report',
        sender: MessageSender.user,
        attachmentName: 'weed_report.pdf',
        attachmentPath: '/tmp/weed_report.pdf',
        attachmentType: 'pdf',
      );
      final json = msg.toJson();
      expect(json['attachmentName'], 'weed_report.pdf');
      expect(json['attachmentPath'], '/tmp/weed_report.pdf');
      expect(json['attachmentType'], 'pdf');
    });
  });
}
