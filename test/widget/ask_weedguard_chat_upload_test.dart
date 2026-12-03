import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weedguard/features/chat/presentation/screens/ask_weedguard_chat_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('AskWeedGuardChatScreen renders template view with interactive input', (tester) async {
    tester.view.physicalSize = const Size(512, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AskWeedGuardChatScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(AskWeedGuardChatScreen), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
