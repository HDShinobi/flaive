import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/floating_nav_bar.dart';

const _items = <FloatingNavItem>[
  (icon: Icons.search, label: 'Tìm'),
  (icon: Icons.library_music_outlined, label: 'Thư viện'),
  (icon: Icons.download_outlined, label: 'Hàng đợi'),
  (icon: Icons.wifi_tethering, label: 'Máy chủ'),
  (icon: Icons.settings_outlined, label: 'Cài đặt'),
];

Future<void> _pump(
  WidgetTester tester, {
  int index = 0,
  ValueChanged<int>? onSelected,
  double width = 390,
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: appTheme(),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: width - 28,
            child: FloatingNavBar(
              items: _items,
              selectedIndex: index,
              onSelected: onSelected ?? (_) {},
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('names the open tab and gives the others a tooltip', (
    tester,
  ) async {
    int? tapped;
    await _pump(tester, onSelected: (i) => tapped = i);
    expect(find.text('Tìm'), findsOneWidget);
    expect(find.text('Hàng đợi'), findsNothing);
    await tester.tap(find.byTooltip('Hàng đợi'));
    expect(tapped, 2);
  });

  testWidgets('tells a screen reader which tab is open', (tester) async {
    await _pump(tester, index: 1);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Thư viện')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Cài đặt')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
  });

  testWidgets('fits a narrow phone with large text, targets stay 48 wide', (
    tester,
  ) async {
    for (var index = 0; index < _items.length; index++) {
      await _pump(tester, index: index, width: 320, textScale: 1.5);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final item in _items) {
        final size = tester.getSize(find.byTooltip(item.label));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
    }
  });
}
