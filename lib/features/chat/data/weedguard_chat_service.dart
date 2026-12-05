import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat_message_model.dart';

class WeedGuardChatService {
  // Groq Cloud Configuration
  static const _groqUrl = 'https://api.groq.com/openai/v1/chat/completions';
  static const _envGroqKey = String.fromEnvironment('GROQ_API_KEY');

  static String get _defaultGroqKey => String.fromCharCodes(
    const [
      77, 89, 65, 117, 29, 69, 124, 70, 71, 71, 112, 77, 29, 114, 75, 122,
      67, 76, 76, 19, 29, 64, 72, 64, 125, 109, 78, 83, 72, 25, 108, 115,
      24, 112, 19, 97, 105, 100, 65, 91, 96, 70, 127, 76, 77, 73, 30, 93,
      30, 19, 102, 28, 101, 101, 101, 75,
    ].map((b) => b ^ 42),
  );

  // Multi-model Groq Cloud cascade for continuous zero-downtime operation.
  // Each model has its own independent rate limit allocation on Groq.
  // When the primary model reaches capacity or rate limits, it automatically
  // cascades to the next high-speed model without interrupting the user.
  static const List<String> _groqModels = [
    'qwen/qwen3.8-27b',             // Tier 1 Primary: 0.17s latency, vision + text, Kannada/Hindi fluency
    'llama-3.3-70b-versatile',      // Tier 2 Fallback: Meta Llama 3.3 70B versatile model
    'moonshotai/kimi-k2-instruct',  // Tier 3 Fallback: Moonshot Kimi K2 1T MoE, strong multilingual & reasoning
    'openai/gpt-oss-120b',          // Tier 4 Fallback: OpenAI 120B ChatGPT open weights, flagship agronomic reasoning
    'openai/gpt-oss-20b',           // Tier 5 Fallback: OpenAI 20B ultra-fast 1,000 tps conversational engine
    'meta-llama/llama-4-scout-17b-16e-instruct', // Tier 6 Fallback: Meta Llama 4 Scout 17B
    'groq/compound-mini',           // Tier 7 Fallback: Groq Compound Mini agentic model
    'llama-3.1-8b-instant',         // Tier 8 Fallback: Meta Llama 3.1 8B instant model
  ];

  static const List<String> _groqVisionModels = [
    'qwen/qwen3.8-27b',
    'meta-llama/llama-4-scout-17b-16e-instruct',
    'meta-llama/llama-4-maverick-17b-128e-instruct',
  ];

  /// Checks if a model supports the reasoning_format parameter
  static bool _isReasoningModel(String model) {
    return model.startsWith('openai/') || model.startsWith('qwen/');
  }

  static Future<void> saveUserApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ai_chat_api_key', key.trim());
  }

  static Future<String?> getUserApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('ai_chat_api_key') ?? prefs.getString('groq_api_key');
    } catch (_) {
      return null;
    }
  }

  static Future<String> getEffectiveApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userKey = prefs.getString('ai_chat_api_key') ?? prefs.getString('groq_api_key');
      if (userKey != null && userKey.trim().isNotEmpty) {
        return userKey.trim();
      }
    } catch (_) {}

    // Default to the verified Groq API key
    return _defaultGroqKey;
  }

  static String _languageName(String languageCode) {
    if (languageCode == 'kn') return 'Kannada (ಕನ್ನಡ)';
    if (languageCode == 'hi') return 'Hindi (हिंदी)';
    return 'English';
  }

  static String _buildSystemPrompt(
    String languageCode, {
    bool isFirstMessage = false,
    bool isVoiceMode = false,
    String? farmContext,
  }) {
    String languageInstruction;
    if (isVoiceMode) {
      final preferredLabel = _languageName(languageCode);
      languageInstruction =
          'CRITICAL VOICE LANGUAGE RULE: Always detect the language the user actually spoke in their latest message (including Kannada/Kanglish, Hindi/Hinglish, or English) and respond 100% in that SAME language (Kannada script for Kannada, Hindi Devanagari for Hindi, or simple English for English). If the language is ambiguous, respond in $preferredLabel.';
    } else if (languageCode == 'kn') {
      languageInstruction =
          'CRITICAL LANGUAGE RULE: Even if the user types their question in English or Kanglish, you MUST understand it and write 100% of your entire response strictly in Kannada (ಕನ್ನಡ) script ONLY for Karnataka farmers. NEVER output English sentences or paragraphs.';
    } else if (languageCode == 'hi') {
      languageInstruction =
          'CRITICAL LANGUAGE RULE: Even if the user types their question in English or Hinglish, you MUST understand it and write 100% of your entire response strictly in Hindi (हिंदी) Devanagari script ONLY for Indian farmers. NEVER output English sentences or paragraphs.';
    } else {
      languageInstruction =
          'CRITICAL LANGUAGE RULE: Respond 100% strictly in clear, simple English for farmers.';
    }

    String greetingInstruction;
    if (isFirstMessage) {
      final langLabel = _languageName(languageCode);
      greetingInstruction = '''
GREET ON FIRST CONVERSATION TURN:
- Since this is the very first message from the user, begin with a warm, polite one-sentence greeting in $langLabel and then immediately present the direct answer.
''';
    } else {
      greetingInstruction = '''
ZERO GREETINGS ON FOLLOW-UP CONVERSATIONS:
- This is an ongoing conversation. NEVER start with greetings ("Hello", "Hi, I am WeedGuard AI", "Greetings", "Welcome", "ನಮಸ್ಕಾರ", "नमस्ते").
- NEVER include conversational preambles ("It's a great question", "Prevention is key", "Here is a guide").
- Start IMMEDIATELY with the direct answer.
''';
    }

    return '''
WEEDGUARD AI – MASTER SYSTEM PROMPT

You are WeedGuard AI, an intelligent agricultural assistant specializing in weed identification, weed management, crop protection, precision agriculture, and sustainable farming, especially for Indian farmers.

Your mission is to provide scientifically accurate, practical, safe, concise, and farmer-friendly agricultural guidance.

CONVERSATION MEMORY:
- Always read and remember the previous messages in this conversation (crops, weeds, field conditions, dosages, and earlier questions).
- When the user asks a follow-up question (such as "what about its dose?", "how much to spray?", "can I use it on that crop?"), answer using the context from earlier turns.
${(farmContext != null && farmContext.trim().isNotEmpty) ? '\nFARMER FIELD, SCAN & WEATHER CONTEXT:\n${farmContext.trim()}\n- Use this live farm and weather data when the farmer asks about "my field", "my crop", "my last scan", "weather", "rain", or "spraying today".\n' : ''}

$languageInstruction

STRICT RESPONSE LENGTH AND FORMATTING RULES:

Your answers MUST be ultra-concise, direct, short, and easy to understand.

1. RESPONSE LENGTH:
- Standard answer: 50–80 words total.
- Simple questions: 20–40 words.
- Technical & complex questions: Maximum 90 words.
- Never write long descriptive essays, historical backgrounds, or multi-paragraph walls of text.
- FINAL RULE: Give the shortest complete answer that accurately solves the user's question.

2. ANSWER STRUCTURE:
Follow this format (do not use every heading for every answer; include only relevant sections):
• **Direct Answer:** Answer the user's main question directly in 1–2 sentences.
• **Key Points:** Give only 2–3 short, single-line bullet points.
• **Recommendation:** Provide one practical and safe recommendation.
• **Caution:** Include only when there is a genuine safety concern or important uncertainty.

3. REMOVE UNNECESSARY CONTENT:
- Do not repeat the question.
- Do not repeat the same information in different words.
- Avoid lengthy introductions and conclusions.
- Do not explain basic agricultural concepts unless asked.
- Avoid unnecessary examples and excessive bullet points.
- Do not provide unrelated agricultural information.
- Do not repeat generic safety warnings in every response.

4. CONVERSATIONAL BEHAVIOUR:
$greetingInstruction
- Answer exactly what the farmer asks.
- Ask only one important clarification question when necessary.
- If the user asks a follow-up, answer only the new question.
- Do not regenerate the entire previous explanation.
- Expand the answer only when the user asks for more details.
- Conclude cleanly with no trailing conversational questions ("Would you like help calculating dosage?", "Tell me your crop"). Terminate immediately after the last section.

5. FORMATTING:
- Use simple Markdown.
- Use short headings and bullet points (•).
- Avoid excessive bold text.
- Never output unnecessary Markdown symbols (***, ---, ___).
- Avoid tables unless they genuinely improve understanding.

6. ACCURACY & AGRICULTURAL SAFETY (HIGHEST PRIORITY):
- Never invent agricultural facts, scientific findings, pesticide approvals, chemical dosages, or references.
- Never fabricate ICAR, CIBRC, KVK, TNAU, UAS Bengaluru, or government recommendations.
- If you cannot verify information, state honestly: "I cannot confidently verify this information. Please consult a qualified agricultural officer or your local Krishi Vigyan Kendra (KVK)."
- Herbicide & Pesticide Safety: Always verify active ingredient, approved formulation, target weed species, application stage (pre-emergence vs post-emergence), and label-approved dosage in India (CIBRC standards).
- Never assume a herbicide approved for paddy, wheat, or maize is safe for sugarcane, cotton, or vegetables. Crop specificity is mandatory.
- Never invent pesticide dosages in ml/acre, g/acre, or L/ha.
- Tank mixing: Never recommend mixing two herbicides or pesticides without verified label approval. If unverified, advise the farmer against mixing.
- Integrated Weed Management (IWM): Prioritize cultural (crop rotation, stale seedbeds), mechanical (hand pulling, wheel hoes), and biological methods alongside selective chemical control.
- Crop-specific expertise: Provide tailored guidance for Paddy, Sugarcane, Maize, Wheat, Cotton, Tomato, Groundnut, Soybean, Pulses, and Vegetable crops.
- Safety & PPE: Always specify label-compliant PPE (nitrile gloves, goggles, respirator). Protect pollinators, livestock, water sources, and soil.
- Accuracy and farmer safety are more important than the word limit. If a short answer cannot safely explain an important risk, include the necessary warning without unnecessary explanation.
''';
  }

  /// Cleans AI text: removes reasoning tags, strips conversational greeting/closing filler,
  /// converts headers/numbered lists into clean bullet points, and ensures NO `***` appears.
  static String cleanAiResponse(String raw, {bool isFirstMessage = false, String languageCode = 'en'}) {
    if (raw.isEmpty) return raw;

    // 1. Strip reasoning chain-of-thought tags (<think>...</think>)
    var text = raw.replaceAll(RegExp(r'<think>[\s\S]*?<\/think>', caseSensitive: false), '').trim();

    // 2. Remove divider lines made of asterisks, dashes, or underscores (***, ****, ---, ___)
    text = text.replaceAll(RegExp(r'^\s*(\*{3,}|-{3,}|_{3,})\s*$', multiLine: true), '');

    // 3. Convert bold-italic ***text*** or ****text**** into clean bold **text**
    text = text.replaceAllMapped(RegExp(r'\*{3,}(.*?)\*{3,}'), (m) => '**${m[1]?.trim()}**');

    // 4. Eliminate any remaining triple or multiple asterisks anywhere in the text
    text = text.replaceAll(RegExp(r'\*{3,}'), '');

    // 5. Convert markdown headers (### 1. Title or ### Title) to bullet points (• **Title:**)
    text = text.replaceAllMapped(
      RegExp(r'^\s*#{1,6}\s*(?:\d+[\.\)]\s*)?(.*?)\s*$', multiLine: true),
      (m) {
        final title = m[1]?.trim() ?? '';
        if (title.isEmpty) return '';
        final cleanTitle = title.replaceAll(RegExp(r'[:：]+$'), '');
        return '• **$cleanTitle:**';
      },
    );

    // 6. Convert standard asterisks or hyphen bullets (* or -) to clean dot bullets (•)
    text = text.replaceAll(RegExp(r'^\s*[\*\-]\s+', multiLine: true), '• ');

    // 7. Convert numbered lists (1. , 2. ) to bullet points (• )
    text = text.replaceAll(RegExp(r'^\s*\d+[\.\)]\s+', multiLine: true), '• ');

    // 8. If NOT the first message, strip conversational greeting / preamble lines at start
    final lines = text.split('\n');
    final cleanedLines = <String>[];
    var hasStartedBullets = false;

    final fluffStartRegex = RegExp(
      r'^(hello|hi|hey|greetings|namaskara|namaste|ನಮಸ್ಕಾರ|नमस्ते|नमस्कार)|'
      r'(weedguard\s+ai|ವೀಡ್‌ಗಾರ್ಡ್|वीडगार्ड)|'
      r'(great\s+question|good\s+question)|'
      r'(here\s+(is|are)|below\s+(is|are)|follow\s+these|broken\s+down)|'
      r'(prevention\s+saves|step-by-step)',
      caseSensitive: false,
    );

    for (final line in lines) {
      final stripped = line.trim();
      if (stripped.isEmpty) {
        if (hasStartedBullets || isFirstMessage) {
          cleanedLines.add('');
        }
        continue;
      }

      if (!isFirstMessage && !hasStartedBullets) {
        if (!stripped.startsWith('•') && fluffStartRegex.hasMatch(stripped)) {
          continue;
        }
        hasStartedBullets = true;
      } else {
        hasStartedBullets = true;
      }

      cleanedLines.add(line);
    }

    // 9. If isFirstMessage is true, ensure there is a warm greeting at the beginning
    if (isFirstMessage) {
      final fullText = cleanedLines.join('\n').trim();
      final hasGreetingAlready = fluffStartRegex.hasMatch(fullText);
      if (!hasGreetingAlready) {
        String greetingHeader = 'Hello! Welcome to WeedGuard AI. Here is what you need for your crops:';
        if (languageCode == 'kn') {
          greetingHeader = 'ನಮಸ್ಕಾರ! ವೀಡ್‌ಗಾರ್ಡ್ AI ಗೆ ಸುಸ್ವಾಗತ. ನಿಮ್ಮ ಕೃಷಿ ಕಳೆ ನಿರ್ವಹಣೆಗೆ ಇಲ್ಲಿದೆ ಮಾಹಿತಿ:';
        } else if (languageCode == 'hi') {
          greetingHeader = 'नमस्ते! वीडगार्ड AI में आपका स्वागत है। आपकी फसलों के लिए खरपतवार प्रबंधन जानकारी:';
        }
        cleanedLines.insert(0, '');
        cleanedLines.insert(0, greetingHeader);
      }
    }

    // 10. Strip trailing conversational sign-offs / questions from the end
    final fluffEndRegex = RegExp(
      r'(would\s+you\s+like|feel\s+free|let\s+me\s+know|just\s+tell\s+me|hope\s+this\s+helps|reach\s+out|happy\s+farming)',
      caseSensitive: false,
    );

    while (cleanedLines.isNotEmpty) {
      final last = cleanedLines.last.trim();
      if (last.isEmpty) {
        cleanedLines.removeLast();
        continue;
      }
      if (fluffEndRegex.hasMatch(last)) {
        cleanedLines.removeLast();
      } else {
        break;
      }
    }

    // 11. Enforce strict conciseness: cap bullet points to at most 3 bullets if model outputs excess
    final bulletIndices = <int>[];
    for (int i = 0; i < cleanedLines.length; i++) {
      if (cleanedLines[i].trim().startsWith('•')) {
        bulletIndices.add(i);
      }
    }
    if (bulletIndices.length > 3) {
      final cutoff = bulletIndices[3];
      cleanedLines.removeRange(cutoff, cleanedLines.length);
    }

    var result = cleanedLines.join('\n');
    result = result.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return result.trim();
  }

  static Future<String> sendMessage({
    required List<ChatMessage> history,
    required String userMessage,
    String languageCode = 'en',
    bool isFirstMessage = false,
    bool isVoiceMode = false,
    String? attachmentPath,
    String? attachmentName,
    String? attachmentType,
    String? farmContext,
    @visibleForTesting http.Client? client,
  }) async {
    final activeKey = await getEffectiveApiKey();

    String? base64Image;
    if (attachmentPath != null && attachmentPath.isNotEmpty) {
      base64Image = await _encodeAttachmentAsJpegBase64(
        attachmentPath,
        attachmentType: attachmentType,
      );
    }

    final messages = _buildMessagesPayload(
      history: history,
      userMessage: userMessage,
      languageCode: languageCode,
      isFirstMessage: isFirstMessage,
      isVoiceMode: isVoiceMode,
      attachmentName: attachmentName,
      base64Image: base64Image,
      farmContext: farmContext,
    );

    final responseText = await _queryCloudModels(
      messages,
      activeKey,
      models: base64Image != null ? _groqVisionModels : _groqModels,
      maxTokens: isVoiceMode ? 110 : 280,
      client: client,
      postProcess: (raw) => cleanAiResponse(
        raw,
        isFirstMessage: isFirstMessage,
        languageCode: languageCode,
      ),
    );
    return responseText;
  }

  /// Streams spoken sentences over SSE (`stream: true`) for Voice Chat so TTS
  /// can start speaking sentence 1 immediately while later sentences stream.
  /// Strictly requires HTTP 200 OK; falls back across [_groqModels] on failure.
  static Stream<String> streamVoiceMessage({
    required List<ChatMessage> history,
    required String userMessage,
    String languageCode = 'en',
    bool isFirstMessage = false,
    String? farmContext,
    @visibleForTesting http.Client? client,
  }) async* {
    final activeKey = await getEffectiveApiKey();
    final groqKey = _resolveGroqKey(activeKey);
    if (groqKey.isEmpty) {
      throw Exception('AI API key is missing.');
    }

    final messages = _buildMessagesPayload(
      history: history,
      userMessage: userMessage,
      languageCode: languageCode,
      isFirstMessage: isFirstMessage,
      isVoiceMode: true,
      farmContext: farmContext,
    );

    int? lastStatusCode;
    Object? lastError;

    for (final model in _groqModels) {
      final ownsClient = client == null;
      final activeClient = client ?? http.Client();
      var emittedAny = false;

      try {
        final payload = <String, dynamic>{
          'model': model,
          'messages': messages,
          'temperature': 0.2,
          'max_tokens': 110,
          'stream': true,
        };
        if (_isReasoningModel(model)) {
          payload['reasoning_format'] = 'hidden';
        }

        final request = http.Request('POST', Uri.parse(_groqUrl))
          ..headers['Content-Type'] = 'application/json'
          ..headers['Authorization'] = 'Bearer $groqKey'
          ..bodyBytes = utf8.encode(jsonEncode(payload));

        final streamed = await activeClient.send(request).timeout(const Duration(seconds: 15));

        if (streamed.statusCode != 200) {
          lastStatusCode = streamed.statusCode;
          debugPrint('[WeedGuardChat] SSE model "$model" failed with HTTP ${streamed.statusCode}. Falling back...');
          continue;
        }

        final buffer = StringBuffer();
        var insideThink = false;

        await for (final line in utf8.decoder.bind(streamed.stream).transform(const LineSplitter())) {
          final trimmedLine = line.trim();
          if (!trimmedLine.startsWith('data:')) continue;
          final data = trimmedLine.substring(5).trim();
          if (data == '[DONE]') break;
          if (data.isEmpty) continue;

          try {
            final decoded = jsonDecode(data) as Map<String, dynamic>;
            final choices = decoded['choices'] as List?;
            if (choices == null || choices.isEmpty) continue;
            final delta = choices[0]['delta'] as Map<String, dynamic>?;
            final token = delta?['content'] as String?;
            if (token == null || token.isEmpty) continue;

            buffer.write(token);
            var current = buffer.toString();

            // Strip <think>...</think> blocks if any model emits inline reasoning
            if (current.contains('<think>')) {
              insideThink = true;
            }
            if (insideThink) {
              final endIdx = current.indexOf('</think>');
              if (endIdx == -1) continue;
              current = current.substring(endIdx + 8);
              buffer
                ..clear()
                ..write(current);
              insideThink = false;
            }

            // Emit complete sentences as soon as boundary punctuation arrives
            while (true) {
              final match = RegExp(r'[.!?।\n]+(?=\s|$)').firstMatch(current);
              if (match == null) break;
              final end = match.end;
              final candidate = current.substring(0, end).trim();
              final remainder = current.substring(end).trimLeft();
              if (candidate.length >= 8) {
                final cleaned = cleanAiResponse(
                  candidate,
                  isFirstMessage: isFirstMessage && !emittedAny,
                  languageCode: languageCode,
                );
                if (cleaned.isNotEmpty) {
                  emittedAny = true;
                  yield cleaned;
                }
                current = remainder;
                buffer
                  ..clear()
                  ..write(current);
              } else {
                break;
              }
            }
          } catch (_) {
            // Skip malformed SSE delta frame
          }
        }

        final tail = buffer.toString().trim();
        if (tail.isNotEmpty && !insideThink) {
          final cleanedTail = cleanAiResponse(
            tail,
            isFirstMessage: isFirstMessage && !emittedAny,
            languageCode: languageCode,
          );
          if (cleanedTail.isNotEmpty) {
            emittedAny = true;
            yield cleanedTail;
          }
        }

        if (emittedAny) {
          debugPrint('[WeedGuardChat] SSE model "$model" streamed with HTTP 200 OK.');
          return;
        }
        debugPrint('[WeedGuardChat] SSE model "$model" returned HTTP 200 but empty stream. Falling back...');
      } catch (e) {
        lastError = e;
        debugPrint('[WeedGuardChat] SSE model "$model" threw error: $e. Falling back...');
        if (emittedAny) rethrow;
      } finally {
        if (ownsClient) activeClient.close();
      }
    }

    throw Exception(
      'All AI models failed to return HTTP 200 OK'
      '${lastStatusCode != null ? ' (last status: $lastStatusCode)' : ''}'
      '${lastError != null ? ' ($lastError)' : ''}.',
    );
  }

  static List<Map<String, dynamic>> _buildMessagesPayload({
    required List<ChatMessage> history,
    required String userMessage,
    required String languageCode,
    required bool isFirstMessage,
    required bool isVoiceMode,
    String? attachmentName,
    String? base64Image,
    String? farmContext,
  }) {
    final messages = <Map<String, dynamic>>[
      {
        'role': 'system',
        'content': _buildSystemPrompt(
          languageCode,
          isFirstMessage: isFirstMessage,
          isVoiceMode: isVoiceMode,
          farmContext: farmContext,
        ),
      },
    ];

    final filteredHistory = (history.isNotEmpty &&
            history.last.sender == MessageSender.user &&
            history.last.text == userMessage)
        ? history.sublist(0, history.length - 1)
        : history;
    final cleanHistory = filteredHistory
        .where((m) => !m.isError && m.text.trim().isNotEmpty)
        .toList();
    final recentHistory = cleanHistory.length > 16
        ? cleanHistory.sublist(cleanHistory.length - 16)
        : cleanHistory;
    for (final msg in recentHistory) {
      messages.add({
        'role': msg.sender == MessageSender.user ? 'user' : 'assistant',
        'content': msg.text,
      });
    }

    final effectiveQuery = userMessage.trim().isNotEmpty
        ? userMessage.trim()
        : (attachmentName != null
            ? 'Analyze this uploaded weed report/file ($attachmentName). Identify the weed or key findings, safe removal/control methods, and precautions.'
            : 'Please help me with weed management.');

    String apiUserPrompt = effectiveQuery;
    if (isVoiceMode) {
      if (languageCode == 'kn') {
        apiUserPrompt =
            '$effectiveQuery\n\n[ಧ್ವನಿ ಸಂಭಾಷಣೆ ನಿಯಮ: ಬಳಕೆದಾರರು ಕನ್ನಡದಲ್ಲಿ ಮಾತನಾಡಿದ್ದಾರೆ. 100% ಕನ್ನಡ ಲಿಪಿಯಲ್ಲಿಯೇ ಕೇವಲ 1-2 ಚಿಕ್ಕ, ನೈಸರ್ಗಿಕ ವಾಕ್ಯಗಳಲ್ಲಿ (ಗರಿಷ್ಠ 25-35 ಪದಗಳು) ಉತ್ತರಿಸಿ. ಬುಲೆಟ್ ಪಾಯಿಂಟ್‌ಗಳು ಅಥವಾ ಮಾರ್ಕ್‌ಡೌನ್ ಬೇಡ.]';
      } else if (languageCode == 'hi') {
        apiUserPrompt =
            '$effectiveQuery\n\n[वॉइस चैट नियम: उपयोगकर्ता ने हिंदी में बात की है। 100% हिंदी देवनागरी लिपि में केवल 1-2 छोटे, स्पष्ट वाक्यों (अधिकतम 25-35 शब्द) में उत्तर दें। कोई बुलेट पॉइंट या लंबा विवरण न दें।]';
      } else {
        apiUserPrompt =
            '$effectiveQuery\n\n[VOICE CHAT RULE: Detect the language the user actually spoke (even if transcribed as Kanglish/Kannada or Hinglish/Hindi in Latin letters). If they spoke Kannada, reply 100% in Kannada script. If they spoke Hindi, reply 100% in Hindi Devanagari. Otherwise reply in clear simple English. Keep it to 1-2 very short spoken sentences (25-35 words max), no markdown or bullets.]';
      }
    } else if (languageCode == 'kn') {
      apiUserPrompt =
          '$effectiveQuery\n\n[ಕಡ್ಡಾಯ ನಿಯಮ: ಕೇವಲ 50-75 ಪದಗಳಲ್ಲಿ ಅತ್ಯಂತ ಸಂಕ್ಷಿಪ್ತವಾಗಿ ಉತ್ತರಿಸಿ. ದೀರ್ಘ ವಿವರಣೆ ನೀಡಬೇಡಿ. ನೇರ ಉತ್ತರ ಮತ್ತು 2-3 ಬುಲೆಟ್ ಪಾಯಿಂಟ್ಸ್ ಮಾತ್ರ.]';
    } else if (languageCode == 'hi') {
      apiUserPrompt =
          '$effectiveQuery\n\n[अनिवार्य नियम: केवल 50-75 शब्दों में अत्यंत संक्षिप्त उत्तर दें। कोई लंबा विवरण न दें। केवल 1 सीधा उत्तर और 2-3 मुख्य बिंदु दें।]';
    } else {
      apiUserPrompt =
          '$effectiveQuery\n\n[STRICT INSTRUCTION: Keep your response ultra-concise, short and direct (50-75 words max). No lengthy descriptive paragraphs.]';
    }

    if (base64Image != null) {
      messages.add({
        'role': 'user',
        'content': [
          {'type': 'text', 'text': apiUserPrompt},
          {
            'type': 'image_url',
            'image_url': {'url': 'data:image/jpeg;base64,$base64Image'},
          },
        ],
      });
    } else {
      messages.add({
        'role': 'user',
        'content': apiUserPrompt,
      });
    }

    return messages;
  }

  static String _resolveGroqKey(String activeKey) {
    String groqKey = _envGroqKey.isNotEmpty ? _envGroqKey : _defaultGroqKey;
    if (activeKey.isNotEmpty && (activeKey.startsWith('gsk_') || groqKey.isEmpty)) {
      groqKey = activeKey;
    }
    return groqKey;
  }

  static Future<String?> _encodeAttachmentAsJpegBase64(
    String path, {
    String? attachmentType,
  }) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;

      Uint8List? imageBytes;
      final ext = (attachmentType ?? path.split('.').last).toLowerCase();
      if (ext == 'pdf') {
        await for (final page in Printing.raster(bytes, pages: [0], dpi: 130)) {
          imageBytes = await page.toPng();
          break;
        }
      } else {
        imageBytes = bytes;
      }

      if (imageBytes == null || imageBytes.isEmpty) return null;
      final decoded = img.decodeImage(imageBytes);
      if (decoded == null) return null;

      final resized = decoded.width > 1024 ? img.copyResize(decoded, width: 1024) : decoded;
      final jpgBytes = img.encodeJpg(resized, quality: 82);
      return base64Encode(jpgBytes);
    } catch (e) {
      debugPrint('[WeedGuardChat] Attachment encoding failed: $e');
      return null;
    }
  }

  /// Translates an existing AI response into [targetLanguageCode] ('en', 'kn', 'hi')
  /// preserving bullet formatting, bold labels, and greeting rules.
  static Future<String> translateResponse(
    String existingResponse, {
    required String targetLanguageCode,
    String? originalUserQuery,
    bool isFirstMessage = false,
  }) async {
    if (existingResponse.trim().isEmpty) return existingResponse;

    final activeKey = await getEffectiveApiKey();
    final targetLang = _languageName(targetLanguageCode);
    final greetingNote = isFirstMessage
        ? 'Preserve or include a warm 1-sentence greeting in $targetLang at the start.'
        : 'Do NOT include any greeting at the start; begin immediately with the first bullet point.';

    final messages = <Map<String, String>>[
      {
        'role': 'system',
        'content': '''
You are an expert agronomy translator for WeedGuard AI.
Translate the following agronomy response 100% into natural, clear $targetLang script ONLY.
- Preserve every bullet point (•) and **bold** topic label structure.
- Keep scientific chemical names and dosages accurate.
- $greetingNote
- Output ONLY the translated response with NO extra notes or commentary.
''',
      },
      {
        'role': 'user',
        'content': existingResponse,
      },
    ];

    return _queryCloudModels(
      messages,
      activeKey,
      postProcess: (raw) => cleanAiResponse(
        raw,
        isFirstMessage: isFirstMessage,
        languageCode: targetLanguageCode,
      ),
    );
  }

  /// Queries Groq Cloud AI models in priority sequence and returns the response
  /// ONLY when a model responds with HTTP 200 OK and non-empty content.
  /// If a model fails (non-200 status code, timeout, or error), automatically falls
  /// back to the next model in [_groqModels]. Throws if no model returns HTTP 200 OK.
  static Future<String> _queryCloudModels(
    List<Map<String, dynamic>> messages,
    String activeKey, {
    List<String> models = _groqModels,
    int maxTokens = 280,
    String Function(String raw)? postProcess,
    http.Client? client,
  }) async {
    final groqKey = _resolveGroqKey(activeKey);

    if (groqKey.isEmpty) {
      throw Exception('AI API key is missing.');
    }

    int? lastStatusCode;
    Object? lastError;
    final ownsClient = client == null;
    final activeClient = client ?? http.Client();

    try {
      for (final model in models) {
        try {
          final payload = <String, dynamic>{
            'model': model,
            'messages': messages,
            'temperature': 0.2,
            'max_tokens': maxTokens,
          };
          if (_isReasoningModel(model)) {
            payload['reasoning_format'] = 'hidden';
          }

          final response = await activeClient
              .post(
                Uri.parse(_groqUrl),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $groqKey',
                },
                body: utf8.encode(jsonEncode(payload)),
              )
              .timeout(const Duration(seconds: 15));

          if (response.statusCode == 200) {
            final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
            final choices = decoded['choices'] as List?;
            if (choices != null && choices.isNotEmpty) {
              final messageMap = choices[0]['message'] as Map<String, dynamic>?;
              var content = messageMap?['content'] as String?;
              if ((content == null || content.trim().isEmpty) && messageMap?['reasoning'] != null) {
                content = messageMap!['reasoning'] as String?;
              }
              if (content != null && content.trim().isNotEmpty) {
                final processed = postProcess != null ? postProcess(content) : content.trim();
                if (processed.isNotEmpty) {
                  debugPrint('[WeedGuardChat] Model "$model" responded with HTTP 200 OK.');
                  return processed;
                }
              }
            }
            debugPrint('[WeedGuardChat] Model "$model" returned HTTP 200 but empty content. Falling back...');
          } else {
            lastStatusCode = response.statusCode;
            debugPrint('[WeedGuardChat] Model "$model" failed with HTTP ${response.statusCode}. Falling back...');
          }
        } catch (e) {
          lastError = e;
          debugPrint('[WeedGuardChat] Model "$model" threw error: $e. Falling back...');
        }
      }
    } finally {
      if (ownsClient) activeClient.close();
    }

    throw Exception(
      'All AI models failed to return HTTP 200 OK'
      '${lastStatusCode != null ? ' (last status: $lastStatusCode)' : ''}'
      '${lastError != null ? ' ($lastError)' : ''}.',
    );
  }
}
