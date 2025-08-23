import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ses_uygulamasi_deneme/main.dart';

void main() {
  testWidgets('MyApp build test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
