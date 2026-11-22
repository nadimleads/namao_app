import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/app/intro_splash.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name} intro shows the name, then the app', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.of(brightness),
        home: const IntroSplash(child: Scaffold(body: Text('the app'))),
      ));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Namao'), findsOneWidget);
      expect(find.text('Save any video or audio'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('Namao'), findsNothing);
      expect(find.text('the app'), findsOneWidget);
    });
  }

  testWidgets('the page under the intro keeps what it learned during the intro', (tester) async {
    // A link shared into the closed app arrives while the intro plays; it used to be lost.
    var built = 0;
    await tester.pumpWidget(MaterialApp(
      home: IntroSplash(child: _Page(onInit: () => built++)),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    tester.state<_PageState>(find.byType(_Page)).text = 'https://youtu.be/abc';

    await tester.pumpAndSettle();
    expect(find.text('Namao'), findsNothing);
    expect(built, 1, reason: 'the page must not be built again when the intro ends');
    expect(tester.state<_PageState>(find.byType(_Page)).text, 'https://youtu.be/abc');
  });
}

class _Page extends StatefulWidget {
  const _Page({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  String text = '';

  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('the app'));
}
