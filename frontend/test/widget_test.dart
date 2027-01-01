import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('SiraSanté démarre correctement', (WidgetTester tester) async {
    await tester.pumpWidget(const SiraSanteApp());

    expect(find.text('Se connecter'), findsOneWidget);
  });
}
