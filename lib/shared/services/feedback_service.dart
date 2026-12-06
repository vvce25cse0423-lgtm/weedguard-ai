import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';

/// Persists user ratings and feedback to the Supabase `app_feedback` table.
class FeedbackService {
  static Future<void> submitFeedback({
    required int rating,
    List<String> tags = const [],
    String? comment,
    required String source,
  }) async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      await client.from('app_feedback').insert({
        if (user != null) 'user_id': user.id,
        if (user?.email != null) 'user_email': user!.email,
        'rating': rating,
        'tags': tags,
        'comment': (comment ?? '').trim(),
        'source': source,
        'app_version': AppConstants.appVersion,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('[FeedbackService] Remote feedback upload skipped: $e');
    }
  }
}
