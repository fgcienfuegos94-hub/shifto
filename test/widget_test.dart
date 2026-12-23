import 'package:flutter_test/flutter_test.dart';
import 'package:shifto/main.dart';

void main() {
  testWidgets('ShiftoApp builds', (WidgetTester tester) async {
    await tester.pumpWidget(const ShiftoApp());
    expect(find.byType(ShiftoApp), findsOneWidget);
  });
}
