import 'package:flutter_test/flutter_test.dart';
import 'package:sesuygulamasideneme/main.dart';

void main() {
  testWidgets('MyApp build test', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
