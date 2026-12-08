import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simrt_mobile/main.dart';

void main() {
  testWidgets('SIMRT Mobile menampilkan layar login awal', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SimrtMobileApp());
    await tester.pumpAndSettle();

    expect(find.text('SIMRT Mobile'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });
}
