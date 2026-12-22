import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('KiraKira app renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const KiraKiraApp());
    expect(find.text('Welcome Back'), findsOneWidget);
  });
}
