import 'package:flutter_test/flutter_test.dart';
import 'package:school_schedule/main.dart';

void main() {
  testWidgets('shows the school timetable screen', (tester) async {
    await tester.pumpWidget(const SchoolScheduleApp());
    expect(find.text('Расписание'), findsOneWidget);
  });
}
