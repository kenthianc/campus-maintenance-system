import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('CampusCare shows sign in', (tester) async {
    await tester.pumpWidget(CampusCareApp(api: TestApi()));
    await tester.pumpAndSettle();
    expect(find.text('CampusCare'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}

class TestApi extends CampusCareApi {
  @override
  Future<bool> restore() async => false;
}
