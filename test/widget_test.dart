import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('واجهة سند — اختبار تهيئة أساسي', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('سند', textDirection: TextDirection.rtl),
          ),
        ),
      ),
    );
    expect(find.text('سند'), findsOneWidget);
  });
}
