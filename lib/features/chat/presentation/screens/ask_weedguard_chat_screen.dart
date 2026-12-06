import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../shared/services/feedback_service.dart';
import '../../../../core/providers/app_providers.dart';
import '../../models/chat_message_model.dart';
import '../../data/natural_tts_helper.dart';
import '../../data/weedguard_chat_service.dart';
import '../widgets/voice_pitch_waveform_sheet.dart';
import 'weedguard_voice_chat_screen.dart';

class AskWeedGuardChatScreen extends ConsumerStatefulWidget {
  final String? initialQuery;

  const AskWeedGuardChatScreen({super.key, this.initialQuery});

  @override
  ConsumerState<AskWeedGuardChatScreen> createState() => _AskWeedGuardChatScreenState();
}

class _AskWeedGuardChatScreenState extends ConsumerState<AskWeedGuardChatScreen> {
  final List<ChatMessage> _messages = [];
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = false;
  bool _isTranslating = false;
  bool _showChatView = false;
  String? _activeLanguageCode;

  final NaturalTtsHelper _tts = NaturalTtsHelper();
  String? _currentlySpeakingId;
  final ImagePicker _picker = ImagePicker();
  String? _pendingAttachmentPath;
  String? _pendingAttachmentName;
  String? _pendingAttachmentType;

  final List<Map<String, dynamic>> _quickSuggestions = [
    {
      'text': 'How to control Parthenium (Congress Grass)?',
      'icon': Icons.grass_rounded,
    },
    {
      'text': 'Best time to spray herbicides?',
      'icon': Icons.schedule_rounded,
    },
    {
      'text': 'Pre-emergent vs Post-emergent herbicides?',
      'icon': Icons.science_rounded,
    },
    {
      'text': 'Zero-chemical organic weed recipes?',
      'icon': Icons.eco_rounded,
    },
    {
      'text': 'How to control Purple Nutsedge (Cyperus)?',
      'icon': Icons.pest_control_rounded,
    },
    {
      'text': 'Herbicide dosage calculation per acre',
      'icon': Icons.calculate_outlined,
    },
  ];

  @override
  void initState() {
    super.initState();
    _activeLanguageCode = ref.read(localeProvider).languageCode;
    _initTts();
    if (widget.initialQuery == null || widget.initialQuery!.trim().isEmpty) {
      _restoreLatestSessionIfAvailable();
    }
  }

  Future<void> _restoreLatestSessionIfAvailable() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('weedguard_active_chat_cleared') == true) return;
      final raw = prefs.getString('weedguard_chat_history_v1');
      if (raw == null || raw.isEmpty) return;
      final historyList = jsonDecode(raw) as List<dynamic>;
      if (historyList.isEmpty) return;
      final latest = historyList.first as Map<String, dynamic>;
      final msgsJson = latest['messages'] as List<dynamic>? ?? [];
      if (msgsJson.isEmpty) return;

      final restored = msgsJson
          .map((m) {
            final map = m as Map<String, dynamic>;
            return ChatMessage(
              id: map['id'] as String? ??
                  'restored_${DateTime.now().millisecondsSinceEpoch}',
              text: map['text'] as String? ?? '',
              sender: (map['isUser'] as bool? ?? false)
                  ? MessageSender.user
                  : MessageSender.ai,
              isError: map['isError'] as bool? ?? false,
            );
          })
          .where((m) => m.text.trim().isNotEmpty)
          .toList();

      if (mounted && restored.isNotEmpty && _messages.isEmpty) {
        setState(() {
          _messages.addAll(restored);
          _showChatView = true;
        });
        _scrollToBottom();
      }
    } catch (_) {}
  }

  Future<void> _translateExistingMessages(String targetLang) async {
    final aiIndices = <int>[];
    for (int i = 0; i < _messages.length; i++) {
      if (_messages[i].sender == MessageSender.ai && !_messages[i].isError) {
        aiIndices.add(i);
      }
    }
    if (aiIndices.isEmpty) return;

    setState(() => _isTranslating = true);
    try {
      final firstAiIndex = aiIndices.first;
      final translatedResults = await Future.wait(
        aiIndices.map((idx) {
          final msg = _messages[idx];
          String? userQuery;
          if (idx > 0 && _messages[idx - 1].sender == MessageSender.user) {
            userQuery = _messages[idx - 1].text;
          }
          return WeedGuardChatService.translateResponse(
            msg.text,
            targetLanguageCode: targetLang,
            originalUserQuery: userQuery,
            isFirstMessage: idx == firstAiIndex,
          );
        }),
      );

      if (mounted) {
        setState(() {
          for (int k = 0; k < aiIndices.length; k++) {
            final idx = aiIndices[k];
            final orig = _messages[idx];
            _messages[idx] = ChatMessage(
              id: orig.id,
              text: translatedResults[k],
              sender: MessageSender.ai,
              timestamp: orig.timestamp,
            );
          }
          _isTranslating = false;
        });
        _saveCurrentSessionToHistory();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isTranslating = false);
      }
    }
  }

  Future<void> _initTts() async {
    await _tts.init(
      onComplete: () {
        if (mounted) setState(() => _currentlySpeakingId = null);
      },
      onError: (_) {
        if (mounted) setState(() => _currentlySpeakingId = null);
      },
      onCancel: () {
        if (mounted) setState(() => _currentlySpeakingId = null);
      },
    );
  }

  @override
  void dispose() {
    _tts.stop();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _speakText(String messageId, String text) async {
    if (_currentlySpeakingId == messageId) {
      await _tts.stop();
      setState(() => _currentlySpeakingId = null);
      return;
    }

    setState(() => _currentlySpeakingId = messageId);
    final lang = ref.read(localeProvider).languageCode;
    await _tts.speak(text, fallbackLanguageCode: lang);
  }

  Future<void> _handleSubmitted(String text) async {
    final query = text.trim();
    final attachmentPath = _pendingAttachmentPath;
    final attachmentName = _pendingAttachmentName;
    final attachmentType = _pendingAttachmentType;
    if ((query.isEmpty && attachmentPath == null) || _isLoading) return;

    _textController.clear();
    HapticFeedback.lightImpact();

    final displayQuery = query.isNotEmpty
        ? query
        : 'Uploaded ${attachmentType?.toUpperCase() ?? 'File'}: $attachmentName';

    final userMessage = ChatMessage(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}',
      text: displayQuery,
      sender: MessageSender.user,
      attachmentName: attachmentName,
      attachmentPath: attachmentPath,
      attachmentType: attachmentType,
    );

    // Identify if this is the very first user message of the conversation
    final isFirstMessage = _messages.where((m) => m.sender == MessageSender.user).isEmpty;

    setState(() {
      _pendingAttachmentPath = null;
      _pendingAttachmentName = null;
      _pendingAttachmentType = null;
      _messages.add(userMessage);
      _isLoading = true;
      _showChatView = true;
    });
    _scrollToBottom();

    var lang = ref.read(localeProvider).languageCode;
    if (RegExp(r'[\u0C80-\u0CFF]').hasMatch(query)) {
      lang = 'kn';
      if (_activeLanguageCode != 'kn') {
        _activeLanguageCode = 'kn';
        ref.read(localeProvider.notifier).setLocale(const Locale('kn'));
      }
    } else if (RegExp(r'[\u0900-\u097F]').hasMatch(query)) {
      lang = 'hi';
      if (_activeLanguageCode != 'hi') {
        _activeLanguageCode = 'hi';
        ref.read(localeProvider.notifier).setLocale(const Locale('hi'));
      }
    }

    try {
      final responseText = await WeedGuardChatService.sendMessage(
        history: _messages,
        userMessage: query,
        languageCode: lang,
        isFirstMessage: isFirstMessage,
        attachmentPath: attachmentPath,
        attachmentName: attachmentName,
        attachmentType: attachmentType,
      );

      if (mounted) {
        setState(() {
          _messages.add(
            ChatMessage(
              id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
              text: responseText,
              sender: MessageSender.ai,
            ),
          );
          _isLoading = false;
        });
        _scrollToBottom();
        _saveCurrentSessionToHistory();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            ChatMessage(
              id: 'err_${DateTime.now().millisecondsSinceEpoch}',
              text: 'Unable to get a response from AI models (HTTP 200 OK not received). Please check your network or try again.',
              sender: MessageSender.ai,
              isError: true,
            ),
          );
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  Future<void> _saveCurrentSessionToHistory() async {
    if (_messages.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('weedguard_chat_history_v1');
      List<dynamic> historyList = [];
      if (raw != null) {
        historyList = jsonDecode(raw) as List<dynamic>;
      }

      final firstUserMsg = _messages.firstWhere(
        (m) => m.sender == MessageSender.user,
        orElse: () => _messages.first,
      );
      final title = firstUserMsg.text.length > 50
          ? '${firstUserMsg.text.substring(0, 48)}...'
          : firstUserMsg.text;

      final session = {
        'id': 'sess_${DateTime.now().millisecondsSinceEpoch}',
        'title': title,
        'timestamp': DateTime.now().toIso8601String(),
        'messages': _messages
            .map((m) => {
                  'id': m.id,
                  'text': m.text,
                  'isUser': m.sender == MessageSender.user,
                  'isError': m.isError,
                })
            .toList(),
      };

      // Check if session with same title exists, update it or prepend
      historyList.removeWhere((item) => item['title'] == title);
      historyList.insert(0, session);

      if (historyList.length > 25) {
        historyList = historyList.sublist(0, 25);
      }
      await prefs.setString('weedguard_chat_history_v1', jsonEncode(historyList));
      await prefs.setBool('weedguard_active_chat_cleared', false);
    } catch (_) {}
  }

  Future<void> _bookmarkMessage(String content) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('weedguard_saved_results_v1');
      List<dynamic> saved = [];
      if (raw != null) {
        saved = jsonDecode(raw) as List<dynamic>;
      }

      final lines = content.split('\n').where((l) => l.trim().isNotEmpty).toList();
      String title = 'WeedGuard Advisory';
      if (lines.isNotEmpty) {
        title = lines.first.replaceAll('*', '').replaceAll('#', '').replaceAll('•', '').trim();
      }
      if (title.length > 45) {
        title = '${title.substring(0, 43)}...';
      }

      saved.insert(0, {
        'id': 'saved_${DateTime.now().millisecondsSinceEpoch}',
        'title': title,
        'content': content,
        'timestamp': DateTime.now().toIso8601String(),
      });

      await prefs.setString('weedguard_saved_results_v1', jsonEncode(saved));

      if (mounted) {
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.bookmark_added_rounded, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Advisory saved to Saved Results! 🔖'),
              ],
            ),
            backgroundColor: Color(0xFF1B4332),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {}
  }

  void _clearChat() {
    HapticFeedback.mediumImpact();
    _tts.stop();
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setBool('weedguard_active_chat_cleared', true))
        .catchError((_) => false);
    setState(() {
      _currentlySpeakingId = null;
      _messages.clear();
      _showChatView = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Chat conversation cleared.'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// Custom Pop-up Menu matching the user's cropped design exactly
  void _showCustomMenu(BuildContext context) {
    HapticFeedback.lightImpact();
    final mediaQuery = MediaQuery.of(context);
    final topPadding = mediaQuery.padding.top + 50.0;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Menu',
      barrierColor: Colors.black.withValues(alpha: 0.35),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, anim1, anim2) {
        const double menuWidth = 265.0;
        const double menuHeight = menuWidth * (434.0 / 382.0); // ~301 px

        return SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: EdgeInsets.only(top: topPadding, right: 14),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: menuWidth,
                  height: menuHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.24),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      width: menuWidth,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFDCEEE0), width: 1.2),
                      ),
                      child: Builder(
                        builder: (context) {
                          final lang = _activeLanguageCode ?? ref.read(localeProvider).languageCode;
                          final items = <(IconData, String, VoidCallback)>[
                            (
                              Icons.history_rounded,
                              lang == 'kn'
                                  ? 'ಚಾಟ್ ಇತಿಹಾಸ'
                                  : (lang == 'hi' ? 'चैट इतिहास' : 'Chat History'),
                              () {
                                Navigator.of(ctx).pop();
                                _showChatHistory();
                              },
                            ),
                            (
                              Icons.bookmark_border_rounded,
                              lang == 'kn'
                                  ? 'ಉಳಿಸಿದ ಫಲಿತಾಂಶಗಳು'
                                  : (lang == 'hi' ? 'सहेजे गए परिणाम' : 'Saved Results'),
                              () {
                                Navigator.of(ctx).pop();
                                _showSavedResults();
                              },
                            ),
                            (
                              Icons.translate_rounded,
                              lang == 'kn'
                                  ? 'ಭಾಷೆ'
                                  : (lang == 'hi' ? 'भाषा' : 'Language'),
                              () {
                                Navigator.of(ctx).pop();
                                _showLanguagePicker();
                              },
                            ),
                            (
                              Icons.info_outline_rounded,
                              lang == 'kn'
                                  ? 'ಬಳಸುವ ವಿಧಾನ'
                                  : (lang == 'hi' ? 'उपयोग कैसे करें' : 'How to Use'),
                              () {
                                Navigator.of(ctx).pop();
                                _showHowToUse();
                              },
                            ),
                            (
                              Icons.help_outline_rounded,
                              lang == 'kn'
                                  ? 'ಸಹಾಯ ಮತ್ತು ಪ್ರತಿಕ್ರಿಯೆ'
                                  : (lang == 'hi' ? 'सहायता और प्रतिक्रिया' : 'Help & Feedback'),
                              () {
                                Navigator.of(ctx).pop();
                                _showHelpAndFeedback();
                              },
                            ),
                          ];

                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (int i = 0; i < items.length; i++) ...[
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    splashColor: const Color(0xFF1B4332).withValues(alpha: 0.12),
                                    highlightColor: const Color(0xFF1B4332).withValues(alpha: 0.06),
                                    onTap: items[i].$3,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                                      child: Row(
                                        children: [
                                          Icon(items[i].$1, color: const Color(0xFF1B5E20), size: 22),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Text(
                                              items[i].$2,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF1A1A1A),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                if (i < items.length - 1)
                                  const Divider(height: 1, thickness: 1, color: Color(0xFFEAF3EC)),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        return FadeTransition(
          opacity: anim1,
          child: ScaleTransition(
            alignment: const Alignment(0.85, -0.9),
            scale: CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
            child: child,
          ),
        );
      },
    );
  }

  // ── Menu Option 1: Chat History ──────────────────────────────────────────
  Future<void> _showChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('weedguard_chat_history_v1');
    List<dynamic> history = [];
    if (raw != null) {
      try {
        history = jsonDecode(raw) as List<dynamic>;
      } catch (_) {}
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          height: MediaQuery.of(context).size.height * 0.72,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.history_rounded, color: Color(0xFF1B4332), size: 26),
                      SizedBox(width: 10),
                      Text(
                        'Chat History',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1B4332),
                        ),
                      ),
                    ],
                  ),
                  if (history.isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Clear All', style: TextStyle(fontWeight: FontWeight.w700)),
                      onPressed: () async {
                        await prefs.remove('weedguard_chat_history_v1');
                        setSheetState(() => history.clear());
                        if (mounted) {
                          setState(() => _messages.clear());
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: history.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFE8F5E9),
                              ),
                              child: const Icon(Icons.forum_outlined, size: 48, color: Color(0xFF2D6A4F)),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'No chat history yet',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1B4332)),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Questions you ask WeedGuard AI will appear here for easy access.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: history.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = history[index] as Map<String, dynamic>;
                          final title = item['title'] ?? 'Agronomy Inquiry';
                          final dateStr = item['timestamp'] != null
                              ? DateTime.tryParse(item['timestamp'])?.toLocal().toString().substring(0, 16) ?? ''
                              : '';
                          final msgs = (item['messages'] as List<dynamic>?) ?? [];

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFFD8F3DC),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF1B4332), size: 20),
                            ),
                            title: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                            ),
                            subtitle: Text(
                              '$dateStr • ${msgs.length} messages',
                              style: const TextStyle(fontSize: 12, color: Colors.black54),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.grey),
                              onPressed: () async {
                                history.removeAt(index);
                                if (history.isEmpty) {
                                  await prefs.remove('weedguard_chat_history_v1');
                                  if (mounted) {
                                    setState(() => _messages.clear());
                                  }
                                } else {
                                  await prefs.setString('weedguard_chat_history_v1', jsonEncode(history));
                                }
                                setSheetState(() {});
                              },
                            ),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              setState(() {
                                _messages.clear();
                                for (final m in msgs) {
                                  _messages.add(
                                    ChatMessage(
                                      id: m['id'] ?? 'm_${DateTime.now().millisecondsSinceEpoch}',
                                      text: m['text'] ?? '',
                                      sender: (m['isUser'] ?? false) ? MessageSender.user : MessageSender.ai,
                                      isError: m['isError'] ?? false,
                                    ),
                                  );
                                }
                                _showChatView = true;
                              });
                            },
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B4332),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.add_comment_rounded, size: 20),
                  label: const Text('Start New Topic', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _clearChat();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Menu Option 2: Saved Results ─────────────────────────────────────────
  Future<void> _showSavedResults() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('weedguard_saved_results_v1');
    List<dynamic> saved = [];
    if (raw != null) {
      try {
        saved = jsonDecode(raw) as List<dynamic>;
      } catch (_) {}
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          height: MediaQuery.of(context).size.height * 0.75,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.bookmark_rounded, color: Color(0xFF1B4332), size: 26),
                      SizedBox(width: 10),
                      Text(
                        'Saved Results',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1B4332),
                        ),
                      ),
                    ],
                  ),
                  if (saved.isNotEmpty)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                      onPressed: () async {
                        await prefs.remove('weedguard_saved_results_v1');
                        setSheetState(() => saved.clear());
                      },
                      child: const Text('Clear All', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: saved.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFE8F5E9),
                              ),
                              child: const Icon(Icons.bookmark_border_rounded, size: 48, color: Color(0xFF2D6A4F)),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'No saved results yet',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1B4332)),
                            ),
                            const SizedBox(height: 6),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                'Tap the bookmark icon 🔖 next to any AI advisory to save it here for offline reference.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: Colors.grey),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: saved.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = saved[index] as Map<String, dynamic>;
                          final title = item['title'] ?? 'Agronomy Advisory';
                          final content = item['content'] ?? '';
                          final dateStr = item['timestamp'] != null
                              ? DateTime.tryParse(item['timestamp'])?.toLocal().toString().substring(0, 16) ?? ''
                              : '';

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9FCFA),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFD8F3DC)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF1B4332)),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                      onPressed: () async {
                                        saved.removeAt(index);
                                        await prefs.setString('weedguard_saved_results_v1', jsonEncode(saved));
                                        setSheetState(() {});
                                      },
                                    ),
                                  ],
                                ),
                                Text(
                                  content,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.4),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      dateStr,
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                    ),
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.volume_up_rounded, size: 18, color: Color(0xFF2D6A4F)),
                                          tooltip: 'Read aloud',
                                          onPressed: () => _speakText('saved_$index', content),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.grey),
                                          tooltip: 'Copy',
                                          onPressed: () {
                                            Clipboard.setData(ClipboardData(text: content));
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Copied advisory to clipboard!'),
                                                duration: Duration(seconds: 1),
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Menu Option 3: Language (English / ಕನ್ನಡ) ───────────────────────────
  void _showLanguagePicker() {
    final currentLang = ref.read(localeProvider).languageCode;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(Icons.translate_rounded, color: Color(0xFF1B4332), size: 24),
                  SizedBox(width: 10),
                  Text(
                    'Select App Language',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B4332),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Option 1: English
              _buildLanguageTile(
                ctx: ctx,
                title: 'English',
                subtitle: 'English language',
                code: 'en',
                isSelected: currentLang == 'en',
                onSelect: () async {
                  await ref.read(localeProvider.notifier).setLocale(const Locale('en'));
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Language switched to English'),
                        backgroundColor: Color(0xFF1B4332),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
              ),

              const Divider(height: 10),

              // Option 2: Kannada (ಕನ್ನಡ)
              _buildLanguageTile(
                ctx: ctx,
                title: 'ಕನ್ನಡ (Kannada)',
                subtitle: 'ಕರ್ನಾಟಕದ ರೈತರಿಗಾಗಿ ಕನ್ನಡ ಭಾಷೆ',
                code: 'kn',
                isSelected: currentLang == 'kn',
                onSelect: () async {
                  await ref.read(localeProvider.notifier).setLocale(const Locale('kn'));
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('ಭಾಷೆಯನ್ನು ಕನ್ನಡಕ್ಕೆ ಯಶಸ್ವಿಯಾಗಿ ಬದಲಾಯಿಸಲಾಗಿದೆ'),
                        backgroundColor: Color(0xFF1B4332),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
              ),

              const Divider(height: 10),

              // Option 3: Hindi (हिंदी)
              _buildLanguageTile(
                ctx: ctx,
                title: 'हिंदी (Hindi)',
                subtitle: 'भारतीय किसानों के लिए हिंदी भाषा',
                code: 'hi',
                isSelected: currentLang == 'hi',
                onSelect: () async {
                  await ref.read(localeProvider.notifier).setLocale(const Locale('hi'));
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('भाषा हिंदी में सफलतापूर्वक बदल दी गई है'),
                        backgroundColor: Color(0xFF1B4332),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageTile({
    required BuildContext ctx,
    required String title,
    required String subtitle,
    required String code,
    required bool isSelected,
    required VoidCallback onSelect,
  }) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: isSelected ? const Color(0xFFD8F3DC).withValues(alpha: 0.5) : Colors.transparent,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1B4332) : const Color(0xFFE8F5E9),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(
            code.toUpperCase(),
            style: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFF1B4332),
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      trailing: isSelected
          ? const Icon(Icons.check_circle_rounded, color: Color(0xFF1B4332))
          : const Icon(Icons.radio_button_unchecked, color: Colors.grey),
      onTap: onSelect,
    );
  }

  // ── Menu Option 4: How to Use ────────────────────────────────────────────
  void _showHowToUse() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.82,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFF1B4332), size: 26),
                SizedBox(width: 10),
                Text(
                  'How to Use WeedGuard AI',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1B4332),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: ListView(
                children: [
                  _buildHowToCard(
                    number: '1',
                    icon: Icons.camera_alt_rounded,
                    title: 'Identify Weeds with Camera',
                    desc: 'Tap "Identify Weed" or the attachment paperclip 📎 to capture a live field photo. AI visual detection identifies broadleaf, grass, and sedge species instantly.',
                  ),
                  _buildHowToCard(
                    number: '2',
                    icon: Icons.science_rounded,
                    title: 'Precise Herbicide Dosage Math',
                    desc: 'Ask for custom dilution recipes (e.g. per 15L knapsack tank or per acre) for pre-emergent (Pendimethalin, Atrazine) and selective post-emergent molecules.',
                  ),
                  _buildHowToCard(
                    number: '3',
                    icon: Icons.eco_rounded,
                    title: 'Zero-Chemical Organic Solutions',
                    desc: 'Get proven organic agronomy recipes like vinegar + neem bio-spray, straw mulching (4-6 inches), and intercropping with cowpea to starve weeds naturally.',
                  ),
                  _buildHowToCard(
                    number: '4',
                    icon: Icons.cloud_sync_rounded,
                    title: 'Weather-Smart Spray Windows',
                    desc: 'Always verify wind speed (<10 km/h) to avoid spray drift and check rainfastness (minimum 3-4 hours clear weather) before applying any chemical.',
                  ),
                  _buildHowToCard(
                    number: '5',
                    icon: Icons.volume_up_rounded,
                    title: 'Voice Input & Audio Readout',
                    desc: 'Tap the mic 🎙️ to speak your query in Kannada, Hindi, or English. Tap the speaker icon on any response to have the advice read aloud.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B4332),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Got It!', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHowToCard({
    required String number,
    required IconData icon,
    required String title,
    required String desc,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FCFA),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD8F3DC)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFF1B4332),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  number,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: const Color(0xFF2D6A4F), size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: Color(0xFF1B4332)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    desc,
                    style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Menu Option 5: Help & Feedback ───────────────────────────────────────
  void _showHelpAndFeedback() {
    int selectedRating = 5;
    final feedbackController = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Icon(Icons.help_outline_rounded, color: Color(0xFF1B4332), size: 26),
                    SizedBox(width: 10),
                    Text(
                      'Help & Feedback',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1B4332),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Support Helpline Info Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFB7E4C7)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.phone_in_talk_rounded, color: Color(0xFF1B4332), size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Kisan Helpline (Toll-Free): 1800-180-1551',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF1B4332)),
                          ),
                        ],
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Agronomy Email: support@weedguard.ai • Mon-Sat 8:00 AM - 6:00 PM',
                        style: TextStyle(fontSize: 12, color: Colors.black87),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                const Text(
                  'Rate your WeedGuard AI experience:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const SizedBox(height: 8),

                // Star Rating
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    return IconButton(
                      icon: Icon(
                        star <= selectedRating ? Icons.star_rounded : Icons.star_border_rounded,
                        color: Colors.amber.shade700,
                        size: 36,
                      ),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        setSheetState(() => selectedRating = star);
                      },
                    );
                  }),
                ),

                const SizedBox(height: 12),
                const Text(
                  'Your suggestions or feedback:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: feedbackController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Tell us how WeedGuard AI can better serve your farm...',
                    hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
                    filled: true,
                    fillColor: const Color(0xFFF1F5F2),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFB7E4C7)),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),

                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B4332),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final prefs = await SharedPreferences.getInstance();
                      final feedbackData = {
                        'rating': selectedRating,
                        'comment': feedbackController.text.trim(),
                        'timestamp': DateTime.now().toIso8601String(),
                      };
                      await prefs.setString('weedguard_farmer_feedback', jsonEncode(feedbackData));
                      await FeedbackService.submitFeedback(
                        rating: selectedRating,
                        comment: feedbackController.text.trim(),
                        source: 'chat_help_feedback',
                      );

                      if (ctx.mounted) Navigator.of(ctx).pop();
                      HapticFeedback.mediumImpact();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Row(
                            children: [
                              Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                              SizedBox(width: 8),
                              Expanded(child: Text('Thank you! Your feedback helps us improve precision farming.')),
                            ],
                          ),
                          backgroundColor: Color(0xFF1B4332),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 3),
                        ),
                      );
                    },
                    child: const Text('Submit Feedback', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showIdentifyWeedOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(Icons.camera_alt_rounded, color: Color(0xFF1B4332), size: 26),
                  SizedBox(width: 10),
                  Text(
                    'Identify Weed',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B4332),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8F3DC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF1B4332)),
                ),
                title: const Text(
                  'Open Weed Scanner Camera',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Capture live field photo to detect weeds instantly'),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                onTap: () {
                  Navigator.of(ctx).pop();
                  context.push('/scanner');
                },
              ),
              const Divider(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8F3DC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF1B4332)),
                ),
                title: const Text(
                  'Ask AI Weed Identification Guide',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Read visual characteristics, leaf shapes & weed biology'),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _handleSubmitted('How do I identify different types of weeds in my crops, and what visual features (leaf shape, stem, flowering) should I look for?');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _stageAttachment(String path, String name, String type) {
    if (!mounted) return;
    setState(() {
      _pendingAttachmentPath = path;
      _pendingAttachmentName = name;
      _pendingAttachmentType = type.toLowerCase();
    });
  }

  void _clearPendingAttachment() {
    if (!mounted) return;
    setState(() {
      _pendingAttachmentPath = null;
      _pendingAttachmentName = null;
      _pendingAttachmentType = null;
    });
  }

  Widget _buildPendingAttachmentPreview({bool isDark = false}) {
    if (_pendingAttachmentPath == null || _pendingAttachmentName == null) {
      return const SizedBox.shrink();
    }
    final isPdf = _pendingAttachmentType == 'pdf';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF25352C) : const Color(0xFFECF7EE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF2D6A4F).withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: isPdf
                ? Container(
                    width: 40,
                    height: 40,
                    color: const Color(0xFFD32F2F).withValues(alpha: 0.12),
                    child: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFD32F2F), size: 22),
                  )
                : Image.file(
                    File(_pendingAttachmentPath!),
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 40,
                      height: 40,
                      color: const Color(0xFF2D6A4F).withValues(alpha: 0.12),
                      child: const Icon(Icons.image_rounded, color: Color(0xFF2D6A4F), size: 22),
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _pendingAttachmentName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF1B4332),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Type a question or tap Send to analyze',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white70 : const Color(0xFF52796F),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: isDark ? Colors.white70 : const Color(0xFF1B4332),
            ),
            onPressed: _clearPendingAttachment,
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndAnalyzeImage() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(Icons.attach_file_rounded, color: Color(0xFF1B4332), size: 24),
                  SizedBox(width: 10),
                  Text(
                    'Upload Weed Report / Photo',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B4332),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.upload_file_rounded, color: Color(0xFFD32F2F)),
                title: const Text('Upload File (PDF, JPG, PNG)', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Attach weed report or image, then ask or send'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  try {
                    final result = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
                    );
                    final file = result?.files.singleOrNull;
                    if (file != null && file.path != null) {
                      final ext = (file.extension ?? file.name.split('.').last).toLowerCase();
                      final normalizedType = ext == 'jpeg' ? 'jpg' : ext;
                      _stageAttachment(file.path!, file.name, normalizedType);
                    }
                  } catch (_) {}
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF1B4332)),
                title: const Text('Take Photo with Camera', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  try {
                    final photo = await _picker.pickImage(source: ImageSource.camera);
                    if (photo != null) {
                      final ext = photo.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
                      _stageAttachment(photo.path, photo.name, ext);
                    }
                  } catch (_) {}
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF1B4332)),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  try {
                    final image = await _picker.pickImage(source: ImageSource.gallery);
                    if (image != null) {
                      final ext = image.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
                      _stageAttachment(image.path, image.name, ext);
                    }
                  } catch (_) {}
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _triggerVoiceInput() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => VoicePitchWaveformSheet(
        initialLanguageCode: _activeLanguageCode ?? 'kn',
        onSpeechResult: (recognizedQuery, detectedLang) {
          if (recognizedQuery.trim().isNotEmpty) {
            if (detectedLang != _activeLanguageCode) {
              _activeLanguageCode = detectedLang;
              ref.read(localeProvider.notifier).setLocale(Locale(detectedLang));
            }
            _handleSubmitted(recognizedQuery);
          }
        },
      ),
    );
  }

  void _openVoiceChatScreen() {
    HapticFeedback.lightImpact();
    _tts.stop(suppressCancelCallback: true);
    if (mounted && _currentlySpeakingId != null) {
      setState(() => _currentlySpeakingId = null);
    }
    final lang = _activeLanguageCode ?? ref.read(localeProvider).languageCode;
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => WeedGuardVoiceChatScreen(
              initialLanguageCode: lang,
              initialHistory: _messages,
              onTurnCompleted: (userMsg, aiMsg) {
                if (mounted) {
                  setState(() {
                    _messages.add(userMsg);
                    _messages.add(aiMsg);
                  });
                  _saveCurrentSessionToHistory();
                }
              },
            ),
          ),
        )
        .then((_) {
          if (mounted) _initTts();
        });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Locale>(localeProvider, (previous, next) {
      final newCode = next.languageCode;
      if (newCode != _activeLanguageCode) {
        _activeLanguageCode = newCode;
        _translateExistingMessages(newCode);
      }
    });

    if (_showChatView) {
      return _buildChatView(context);
    }
    return _buildTemplateView(context);
  }

  /// Realistic scenic landing view with frosted quick-action cards & interactive composer
  Widget _buildTemplateView(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF5EC),
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // 1. Realistic sunlit crop-field background photo
          Positioned.fill(
            child: Image.asset(
              'assets/images/login_bg.png',
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
          ),
          // 2. Soft sunlit atmospheric veil for crisp readability
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFFF6FBF7).withValues(alpha: 0.94),
                    const Color(0xFFEEF7F0).withValues(alpha: 0.86),
                    const Color(0xFFE8F4EA).withValues(alpha: 0.68),
                    const Color(0xFF1B4332).withValues(alpha: 0.28),
                  ],
                  stops: const [0.0, 0.38, 0.72, 1.0],
                ),
              ),
            ),
          ),
          // 3. Foreground content
          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1B4332)),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(context).pop();
                        },
                      ),
                      ClipOval(
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: Transform.scale(
                            scale: 1.28,
                            child: Image.asset(
                              'assets/images/app_icon.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'WeedGuard AI',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1B4332),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_messages.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() => _showChatView = true);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B4332),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.14),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 13),
                                const SizedBox(width: 5),
                                Text(
                                  'Chat (${_messages.length})',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      IconButton(
                        icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF1B4332)),
                        onPressed: () => _showCustomMenu(context),
                      ),
                    ],
                  ),
                ),

                // Scrollable Hero + 2x2 Quick Action Cards
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                    child: Column(
                      children: [
                        const SizedBox(height: 6),
                        Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2D6A4F).withValues(alpha: 0.24),
                                blurRadius: 20,
                                spreadRadius: 2,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Transform.scale(
                              scale: 1.28,
                              child: Image.asset(
                                'assets/images/app_icon.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          "Hi, I'm WeedGuard AI",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF143625),
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Ask me about weed identification, removal methods, safe herbicides or farming tips.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: const Color(0xFF1B4332).withValues(alpha: 0.8),
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 22),

                        // 2x2 Quick-Action Frosted Cards
                        Row(
                          children: [
                            Expanded(
                              child: _buildRealisticActionCard(
                                icon: Icons.camera_alt_outlined,
                                title: 'Identify\nWeed',
                                accentColor: const Color(0xFF2D6A4F),
                                tintColor: const Color(0xFFE8F5E9),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  _showIdentifyWeedOptions();
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildRealisticActionCard(
                                icon: Icons.science_outlined,
                                title: 'Removal\nMethod',
                                accentColor: const Color(0xFF0077B6),
                                tintColor: const Color(0xFFE3F2FD),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  _handleSubmitted(
                                    'What are the most effective weed removal methods (mechanical, cultural, chemical, and biological) for crop protection?',
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildRealisticActionCard(
                                icon: Icons.verified_user_outlined,
                                title: 'Safe\nHerbicides',
                                accentColor: const Color(0xFFE65100),
                                tintColor: const Color(0xFFFFF3E0),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  _handleSubmitted(
                                    'Which safe herbicides are recommended for weed control without harming crops or soil, and what are their safety precautions?',
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildRealisticActionCard(
                                icon: Icons.tips_and_updates_outlined,
                                title: 'Farming\nTips',
                                accentColor: const Color(0xFF6A1B9A),
                                tintColor: const Color(0xFFF3E5F5),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  _handleSubmitted(
                                    'What are the top practical farming tips, soil practices, and best methods for weed prevention?',
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Staged attachment preview
                if (_pendingAttachmentPath != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _buildPendingAttachmentPreview(),
                  ),

                // Voice Chat badge above composer
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 54, bottom: 6),
                    child: GestureDetector(
                      onTap: _openVoiceChatScreen,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF153F00),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.graphic_eq_rounded, color: Color(0xFF84E865), size: 13),
                            SizedBox(width: 4),
                            Text(
                              'Voice Chat',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Bottom Composer Pill
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.attach_file_rounded, color: Color(0xFF52796F), size: 22),
                          onPressed: _pickAndAnalyzeImage,
                        ),
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            textInputAction: TextInputAction.send,
                            onSubmitted: _handleSubmitted,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1B4332),
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Type your question...',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF6B8A7A),
                                fontWeight: FontWeight.w500,
                              ),
                              filled: false,
                              fillColor: Colors.transparent,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.mic_none_rounded, color: Color(0xFF52796F), size: 22),
                          onPressed: _triggerVoiceInput,
                        ),
                        GestureDetector(
                          onTap: _openVoiceChatScreen,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF153F00),
                              border: Border.all(
                                color: const Color(0xFF84E865),
                                width: 1.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF84E865).withValues(alpha: 0.35),
                                  blurRadius: 6,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.graphic_eq_rounded,
                              color: Color(0xFF84E865),
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => _handleSubmitted(_textController.text),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF1B4332),
                            ),
                            child: const Icon(
                              Icons.arrow_upward_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRealisticActionCard({
    required IconData icon,
    required String title,
    required Color accentColor,
    required Color tintColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1B4332).withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tintColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accentColor, size: 24),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1B4332),
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _buildDynamicSuggestions() {
    final lang = _activeLanguageCode ?? ref.read(localeProvider).languageCode;
    final recentText = _messages
        .where((m) => !m.isError)
        .toList()
        .reversed
        .take(4)
        .map((m) => m.text.toLowerCase())
        .join(' ');

    final dynamicList = <Map<String, dynamic>>[];

    String? detectedCrop;
    const cropChecks = {
      'paddy': 'Paddy',
      'rice': 'Rice',
      'ಭತ್ತ': 'Paddy',
      'धान': 'Paddy',
      'wheat': 'Wheat',
      'ಗೋಧಿ': 'Wheat',
      'गेहूँ': 'Wheat',
      'maize': 'Maize',
      'corn': 'Maize',
      'ಜೋಳ': 'Maize',
      'मक्का': 'Maize',
      'onion': 'Onion',
      'ಈರುಳ್ಳಿ': 'Onion',
      'प्याज': 'Onion',
      'tomato': 'Tomato',
      'ಟೊಮ್ಯಾಟೊ': 'Tomato',
      'टमाटर': 'Tomato',
      'cotton': 'Cotton',
      'ಹತ್ತಿ': 'Cotton',
      'कपास': 'Cotton',
      'sugarcane': 'Sugarcane',
      'ಕಬ್ಬು': 'Sugarcane',
      'गन्ना': 'Sugarcane',
    };
    for (final entry in cropChecks.entries) {
      if (recentText.contains(entry.key)) {
        detectedCrop = entry.value;
        break;
      }
    }

    String? detectedWeed;
    const weedChecks = {
      'parthenium': 'Parthenium',
      'congress grass': 'Parthenium',
      'cyperus': 'Purple Nutsedge',
      'nutsedge': 'Purple Nutsedge',
      'motha': 'Purple Nutsedge',
      'barnyard': 'Barnyard Grass',
      'echinochloa': 'Barnyard Grass',
      'amaranthus': 'Wild Amaranth',
      'pigweed': 'Wild Amaranth',
      'bermuda': 'Bermuda Grass',
      'cynodon': 'Bermuda Grass',
    };
    for (final entry in weedChecks.entries) {
      if (recentText.contains(entry.key)) {
        detectedWeed = entry.value;
        break;
      }
    }

    if (lang == 'kn') {
      if (detectedCrop != null) {
        dynamicList.add({
          'text': '$detectedCrop ಬೆಳೆಗೆ ಸುರಕ್ಷಿತ ಕಳೆನಾಶಕ ಯಾವುದು?',
          'icon': Icons.science_rounded,
        });
        dynamicList.add({
          'text': '$detectedCrop ಬೆಳೆಯಲ್ಲಿ ಸಾವಯವ ಕಳೆ ನಿಯಂತ್ರಣ ಹೇಗೆ?',
          'icon': Icons.eco_rounded,
        });
      }
      if (detectedWeed != null) {
        dynamicList.add({
          'text': '$detectedWeed ಕಳೆಗೆ ಎಕರೆಗೆ ಎಷ್ಟು ಪ್ರಮಾಣ ಬೇಕು?',
          'icon': Icons.calculate_outlined,
        });
      }
      if (recentText.contains('spray') || recentText.contains('herbicide') || recentText.contains('ಸಿಂಪಡ')) {
        dynamicList.add({
          'text': 'ಔಷಧ ಸಿಂಪಡಿಸುವಾಗ ಯಾವ ಮುನ್ನೆಚ್ಚರಿಕೆ ತೆಗೆದುಕೊಳ್ಳಬೇಕು?',
          'icon': Icons.health_and_safety_outlined,
        });
        dynamicList.add({
          'text': 'ಸಿಂಪಡಿಸಲು ದಿನದ ಅತ್ಯುತ್ತಮ ಸಮಯ ಯಾವುದು?',
          'icon': Icons.schedule_rounded,
        });
      }
      dynamicList.addAll([
        {'text': 'ರಾಸಾಯನಿಕ ಮುಕ್ತ ಜೈವಿಕ ಕಳೆ ನಿಯಂತ್ರಣ ವಿಧಾನಗಳು?', 'icon': Icons.eco_rounded},
        {'text': 'ಸಿಂಪಡಿಸುವ ಮೊದಲು ಹವಾಮಾನ ಹೇಗಿರಬೇಕು?', 'icon': Icons.wb_sunny_outlined},
      ]);
    } else if (lang == 'hi') {
      if (detectedCrop != null) {
        dynamicList.add({
          'text': '$detectedCrop फसल के लिए सुरक्षित खरपतवारनाशी क्या है?',
          'icon': Icons.science_rounded,
        });
        dynamicList.add({
          'text': '$detectedCrop में जैविक खरपतवार नियंत्रण कैसे करें?',
          'icon': Icons.eco_rounded,
        });
      }
      if (detectedWeed != null) {
        dynamicList.add({
          'text': '$detectedWeed के लिए प्रति एकड़ कितनी खुराक डालें?',
          'icon': Icons.calculate_outlined,
        });
      }
      if (recentText.contains('spray') || recentText.contains('herbicide') || recentText.contains('छिड़क')) {
        dynamicList.add({
          'text': 'छिड़काव करते समय क्या सावधानियां रखें?',
          'icon': Icons.health_and_safety_outlined,
        });
        dynamicList.add({
          'text': 'छिड़काव के लिए दिन का सबसे अच्छा समय क्या है?',
          'icon': Icons.schedule_rounded,
        });
      }
      dynamicList.addAll([
        {'text': 'बिना रसायन के जैविक खरपतवार उपाय?', 'icon': Icons.eco_rounded},
        {'text': 'छिड़काव से पहले मौसम कैसा होना चाहिए?', 'icon': Icons.wb_sunny_outlined},
      ]);
    } else {
      if (detectedCrop != null) {
        dynamicList.add({
          'text': 'Safe herbicide for $detectedCrop?',
          'icon': Icons.science_rounded,
        });
        dynamicList.add({
          'text': 'Organic weeding plan for $detectedCrop',
          'icon': Icons.eco_rounded,
        });
      }
      if (detectedWeed != null) {
        dynamicList.add({
          'text': 'Exact dosage per acre for $detectedWeed?',
          'icon': Icons.calculate_outlined,
        });
        dynamicList.add({
          'text': 'Best growth stage to remove $detectedWeed?',
          'icon': Icons.schedule_rounded,
        });
      }
      if (recentText.contains('herbicide') ||
          recentText.contains('spray') ||
          recentText.contains('chemical') ||
          recentText.contains('dose')) {
        dynamicList.add({
          'text': 'Safety & PPE precautions while spraying?',
          'icon': Icons.health_and_safety_outlined,
        });
        dynamicList.add({
          'text': 'Zero-chemical organic alternative?',
          'icon': Icons.eco_rounded,
        });
      } else if (recentText.contains('organic') || recentText.contains('bio') || recentText.contains('mulch')) {
        dynamicList.add({
          'text': 'How to prepare neem or vinegar bio-spray?',
          'icon': Icons.science_rounded,
        });
        dynamicList.add({
          'text': 'Best mulching depth to block weeds?',
          'icon': Icons.layers_outlined,
        });
      }
      for (final fallback in _quickSuggestions) {
        if (!dynamicList.any((d) => d['text'] == fallback['text'])) {
          dynamicList.add(fallback);
        }
      }
    }

    final seen = <String>{};
    return dynamicList
        .where((item) => seen.add(item['text'] as String))
        .take(6)
        .toList();
  }

  /// Interactive Chat View: Displayed when question is submitted or card clicked
  Widget _buildChatView(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF4F7F5),
      appBar: AppBar(
        elevation: 2,
        backgroundColor: const Color(0xFF1B4332),
        foregroundColor: Colors.white,
        leadingWidth: 40,
        titleSpacing: 2,
        leading: IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(maxWidth: 38),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () {
            setState(() => _showChatView = false);
          },
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: ClipOval(
                child: Transform.scale(
                  scale: 1.28,
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.shield_rounded,
                      color: Color(0xFF52B788),
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WeedGuard AI',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                  ),
                  Text(
                    'Agronomy Assistant',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFD8F3DC),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Button to toggle back to Template view
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.grid_view_rounded, size: 17),
            label: const Text('Topics', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            onPressed: () {
              setState(() => _showChatView = false);
            },
          ),
          IconButton(
            tooltip: 'More Options',
            padding: const EdgeInsets.only(right: 6, left: 2),
            constraints: const BoxConstraints(maxWidth: 36),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 21),
            onPressed: () => _showCustomMenu(context),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Botanical wallpaper background
          Positioned.fill(
            child: Image.asset(
              'assets/images/chat_bg.jpg',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          // Subtle tint overlay ensuring optimal contrast and readability
          Positioned.fill(
            child: Container(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.82)
                  : Colors.white.withValues(alpha: 0.35),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                if (_isTranslating)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    color: const Color(0xFF1B4332).withValues(alpha: 0.9),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Translating responses...',
                          style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                // Messages chat area
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    itemCount: _messages.length + (_isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length && _isLoading) {
                        return _buildLoadingBubble(isDark);
                      }
                      final msg = _messages[index];
                      return _buildMessageItem(msg, isDark);
                    },
                  ),
                ),

                // Quick suggestions horizontal slider placed directly above the search / input bar
                _buildSuggestionsBar(isDark),

                // Bottom message input field / search bar
                _buildInputBar(isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsBar(bool isDark) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E1E1E).withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.92),
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white12 : const Color(0xFFE5E5E5),
            width: 0.8,
          ),
        ),
      ),
      child: Builder(
        builder: (context) {
          final suggestions = _buildDynamicSuggestions();
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: suggestions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = suggestions[index];
          final suggestion = item['text'] as String;
          final iconData = item['icon'] as IconData;

          return ActionChip(
            avatar: Icon(
              iconData,
              size: 15,
              color: isDark ? const Color(0xFF74C69D) : const Color(0xFF1B4332),
            ),
            label: Text(
              suggestion,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF74C69D) : const Color(0xFF1B4332),
              ),
            ),
            backgroundColor: isDark
                ? const Color(0xFF2D6A4F).withValues(alpha: 0.25)
                : const Color(0xFFD8F3DC).withValues(alpha: 0.55),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isDark ? const Color(0xFF40916C) : const Color(0xFFB7E4C7),
                width: 1,
              ),
            ),
            onPressed: () => _handleSubmitted(suggestion),
          );
        },
      );
        },
      ),
    );
  }

  Widget _buildMessageItem(ChatMessage message, bool isDark) {
    final isUser = message.sender == MessageSender.user;
    final isSpeaking = _currentlySpeakingId == message.id;

    if (isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 48),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (message.attachmentName != null) ...[
                      if (message.attachmentType != 'pdf' && message.attachmentPath != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              File(message.attachmentPath!),
                              height: 130,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          ),
                        )
                      else
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.picture_as_pdf_rounded, color: Colors.white, size: 18),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  message.attachmentName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    SelectableText.rich(
                      _buildMarkdownTextSpan(
                        message.text,
                        isDark: false,
                        isError: false,
                        isUserMessage: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/icons/user_avatar.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFF52B788),
                    child: const Icon(Icons.person, color: Colors.white, size: 18),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // AI Message
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, right: 32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            margin: const EdgeInsets.only(top: 2, right: 8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: ClipOval(
              child: Transform.scale(
                scale: 1.28,
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.eco_rounded,
                    color: Color(0xFF2D6A4F),
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF242424) : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(
                  color: message.isError
                      ? Colors.redAccent.withValues(alpha: 0.5)
                      : (isDark ? Colors.white12 : const Color(0xFFE0E0E0)),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText.rich(
                    _buildMarkdownTextSpan(
                      message.text,
                      isDark: isDark,
                      isError: message.isError,
                      isUserMessage: false,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Bookmark button to save result
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _bookmarkMessage(message.text),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Image.asset(
                            'assets/icons/action_bookmark.png',
                            width: 20,
                            height: 20,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.bookmark_border_rounded,
                              size: 19,
                              color: Color(0xFF2D6A4F),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        height: 14,
                        width: 1,
                        color: isDark ? Colors.white24 : const Color(0xFFD0DDD4),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      // Speak / Read aloud button
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _speakText(message.id, message.text),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: isSpeaking
                              ? const Icon(Icons.stop_circle_rounded, size: 19, color: Colors.redAccent)
                              : Image.asset(
                                  'assets/icons/action_speaker.png',
                                  width: 22,
                                  height: 20,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.volume_up_rounded,
                                    size: 19,
                                    color: Color(0xFF2D6A4F),
                                  ),
                                ),
                        ),
                      ),
                      Container(
                        height: 14,
                        width: 1,
                        color: isDark ? Colors.white24 : const Color(0xFFD0DDD4),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      // Copy to clipboard button
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: message.text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied to clipboard'),
                              duration: Duration(seconds: 1),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Image.asset(
                            'assets/icons/action_copy.png',
                            width: 20,
                            height: 20,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.content_copy_rounded,
                              size: 19,
                              color: Color(0xFF2D6A4F),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Parses markdown headings (`#`, `##`, `###`), bold (`**word**`, `__word__`),
  /// italic (`*word*`, `_word_`), and code (`code`) into rich formatted `TextSpan`s.
  TextSpan _buildMarkdownTextSpan(
    String rawText, {
    required bool isDark,
    required bool isError,
    bool isUserMessage = false,
  }) {
    final defaultColor = isUserMessage
        ? Colors.white
        : (isError
            ? Colors.redAccent
            : (isDark ? Colors.white : const Color(0xFF1A1A1A)));

    final boldColor = isUserMessage
        ? const Color(0xFFD8F3DC)
        : (isError
            ? Colors.redAccent
            : (isDark ? const Color(0xFF74C69D) : const Color(0xFF1B4332)));

    final headingColor = isUserMessage
        ? Colors.white
        : (isError
            ? Colors.redAccent
            : (isDark ? const Color(0xFF95D5B2) : const Color(0xFF1B4332)));

    final codeBg = isUserMessage
        ? Colors.white.withValues(alpha: 0.15)
        : (isDark ? const Color(0xFF333333) : const Color(0xFFE8E8E8));

    final baseStyle = TextStyle(
      fontSize: isUserMessage ? 14.5 : 14.0,
      color: defaultColor,
      height: 1.48,
      fontWeight: isUserMessage ? FontWeight.w500 : FontWeight.w400,
    );

    final List<InlineSpan> spans = [];
    final lines = rawText.split('\n');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      // Detect line-level Heading (#, ##, ###, with or without space)
      final headingMatch = RegExp(r'^(#{1,6})\s*(.*)$').firstMatch(line.trim());
      if (headingMatch != null && headingMatch.group(2)!.trim().isNotEmpty) {
        final level = headingMatch.group(1)!.length;
        final headingText = headingMatch.group(2)!.trim();
        final double headingSize = 14.0 + (level == 1 ? 3.5 : (level == 2 ? 2.5 : 1.5));

        _parseInlineMarkdown(
          headingText,
          baseStyle: baseStyle.copyWith(
            fontSize: headingSize,
            fontWeight: FontWeight.w800,
            color: headingColor,
            height: 1.4,
          ),
          boldColor: headingColor,
          codeBg: codeBg,
          spans: spans,
        );
        if (i < lines.length - 1) {
          spans.add(const TextSpan(text: '\n'));
        }
        continue;
      }

      // Normal or bullet lines
      _parseInlineMarkdown(
        line,
        baseStyle: baseStyle,
        boldColor: boldColor,
        codeBg: codeBg,
        spans: spans,
      );

      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return TextSpan(children: spans);
  }

  void _parseInlineMarkdown(
    String text, {
    required TextStyle baseStyle,
    required Color boldColor,
    required Color codeBg,
    required List<InlineSpan> spans,
  }) {
    final pattern = RegExp(
      r'(?:(?<=\s|^)#{1,6}\s+([^#\n]+))|' // in-line heading: # Sentence
      r'(\*\*(.+?)\*\*)|'                  // **bold**
      r'(__([^_]+)__)|'                    // __bold__
      r'(\*([^\*]+)\*)|'                    // *italic*
      r'(_([^_]+)_)|'                      // _italic_
      r'(`([^`]+)`)',                      // `code`
    );

    int currentIndex = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > currentIndex) {
        spans.add(TextSpan(
          text: text.substring(currentIndex, match.start),
          style: baseStyle,
        ));
      }

      if (match.group(1) != null) {
        // In-line heading: `# Sentence`
        spans.add(TextSpan(
          text: match.group(1)!.trim(),
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w800,
            color: boldColor,
            fontSize: (baseStyle.fontSize ?? 14.0) + 1.5,
          ),
        ));
      } else if (match.group(2) != null) {
        // **bold**
        final boldContent = match.group(3) ?? match.group(2)!.replaceAll('**', '');
        spans.add(TextSpan(
          text: boldContent,
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w800,
            color: boldColor,
          ),
        ));
      } else if (match.group(4) != null) {
        // __bold__
        final boldContent = match.group(5) ?? match.group(4)!.replaceAll('__', '');
        spans.add(TextSpan(
          text: boldContent,
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w800,
            color: boldColor,
          ),
        ));
      } else if (match.group(6) != null) {
        // *italic*
        final italicContent = match.group(7) ?? match.group(6)!.replaceAll('*', '');
        spans.add(TextSpan(
          text: italicContent,
          style: baseStyle.copyWith(
            fontStyle: FontStyle.italic,
          ),
        ));
      } else if (match.group(8) != null) {
        // _italic_
        final italicContent = match.group(9) ?? match.group(8)!.replaceAll('_', '');
        spans.add(TextSpan(
          text: italicContent,
          style: baseStyle.copyWith(
            fontStyle: FontStyle.italic,
          ),
        ));
      } else if (match.group(10) != null) {
        // `code`
        final codeContent = match.group(11) ?? match.group(10)!.replaceAll('`', '');
        spans.add(TextSpan(
          text: codeContent,
          style: baseStyle.copyWith(
            fontFamily: 'monospace',
            backgroundColor: codeBg,
            fontSize: (baseStyle.fontSize ?? 14.0) - 1.0,
          ),
        ));
      }

      currentIndex = match.end;
    }

    if (currentIndex < text.length) {
      spans.add(TextSpan(
        text: text.substring(currentIndex),
        style: baseStyle,
      ));
    }
  }

  Widget _buildLoadingBubble(bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: ClipOval(
              child: Transform.scale(
                scale: 1.28,
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.eco_rounded,
                    color: Color(0xFF2D6A4F),
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF242424) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? Colors.white12 : const Color(0xFFE0E0E0),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2D6A4F)),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'WeedGuard AI is thinking...',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E1E1E).withValues(alpha: 0.95)
            : Colors.white.withValues(alpha: 0.95),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPendingAttachmentPreview(isDark: isDark),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.attach_file_rounded, color: Color(0xFF1B4332)),
                onPressed: _pickAndAnalyzeImage,
              ),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF3F6F4),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? Colors.white12 : const Color(0xFFDCE3DF),
                      width: 1,
                    ),
                  ),
                  child: TextField(
                    controller: _textController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _handleSubmitted,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    decoration: InputDecoration(
                      hintText: _pendingAttachmentPath != null
                          ? 'Ask about this file or tap Send...'
                          : 'Type your question...',
                      hintStyle: TextStyle(
                        fontSize: 13.5,
                        color: isDark ? Colors.white54 : Colors.black45,
                      ),
                      filled: false,
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.mic_rounded, color: Color(0xFF1B4332)),
                onPressed: _triggerVoiceInput,
              ),
              const SizedBox(width: 2),
              IconButton(
                tooltip: 'Voice Chat',
                icon: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF153F00),
                    border: Border.all(color: const Color(0xFF84E865), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF84E865).withValues(alpha: 0.35),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.graphic_eq_rounded, color: Color(0xFF84E865), size: 16),
                ),
                onPressed: _openVoiceChatScreen,
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () => _handleSubmitted(_textController.text),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
