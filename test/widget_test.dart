import 'package:flutter_test/flutter_test.dart';
import 'package:stampdesk/main.dart';

void main() {
  testWidgets('StampDesk app widget can be constructed', (tester) async {
    expect(const StampDeskApp(), isA<StampDeskApp>());
  });
}
