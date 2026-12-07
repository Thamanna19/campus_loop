import 'package:flutter_test/flutter_test.dart';
import 'package:campus_loop/main.dart';

void main() {
  testWidgets('CampusLoop app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const CampusLoopApp());

    expect(find.byType(CampusLoopApp), findsOneWidget);
  });
}