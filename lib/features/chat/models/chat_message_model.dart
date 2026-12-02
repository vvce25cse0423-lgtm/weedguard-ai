enum MessageSender { user, ai }

class ChatMessage {
  final String id;
  final String text;
  final MessageSender sender;
  final DateTime timestamp;
  final bool isError;
  final String? attachmentName;
  final String? attachmentPath;
  final String? attachmentType; // 'pdf', 'jpg', 'png'

  ChatMessage({
    required this.id,
    required this.text,
    required this.sender,
    DateTime? timestamp,
    this.isError = false,
    this.attachmentName,
    this.attachmentPath,
    this.attachmentType,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'sender': sender == MessageSender.user ? 'user' : 'assistant',
        'timestamp': timestamp.toIso8601String(),
        'isError': isError,
        if (attachmentName != null) 'attachmentName': attachmentName,
        if (attachmentPath != null) 'attachmentPath': attachmentPath,
        if (attachmentType != null) 'attachmentType': attachmentType,
      };
}
