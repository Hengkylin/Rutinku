import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/widgets/primary_button.dart';

/// PrimaryButton: komponen tombol bersama kelima layar autentikasi.
void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('menampilkan teks dan memanggil onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(PrimaryButton(text: 'Login', onPressed: () => taps++)),
    );

    await tester.tap(find.text('Login'));
    expect(taps, 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('loading: indikator tampil dan tombol nonaktif', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(PrimaryButton(text: 'Login', isLoading: true, onPressed: () => taps++)),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Login'), findsNothing);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
    await tester.tap(find.byType(PrimaryButton));
    expect(taps, 0);
  });

  testWidgets('onPressed null: tombol nonaktif tanpa indikator', (tester) async {
    await tester.pumpWidget(
      wrap(const PrimaryButton(text: 'Verifikasi Kode', onPressed: null)),
    );

    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
    expect(find.text('Verifikasi Kode'), findsOneWidget);
  });
}
