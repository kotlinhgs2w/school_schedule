import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:school_schedule/main.dart';

void main() {
  testWidgets('shows the school timetable screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SchoolScheduleApp());
    await tester.pumpAndSettle();
    expect(find.text('Расписание'), findsOneWidget);
  });
}
