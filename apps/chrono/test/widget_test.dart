import 'package:chrono/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ChronoApp renders foundation shell cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const ChronoApp());
    expect(find.text('Chrono — Date Intelligence'), findsOneWidget);
    expect(find.text('Rust Date Engine Foundation Ready'), findsOneWidget);
  });
}
