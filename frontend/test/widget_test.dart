import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('KiraKira app renders title', (WidgetTester tester) async {
    await tester.pumpWidget(const KiraKiraApp());
    expect(find.text('KiraKira AI'), findsOneWidget);
  });
}
