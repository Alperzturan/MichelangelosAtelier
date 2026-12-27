import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:mobile/main.dart' as app;
import 'package:mobile/screens/admin_dashboard_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/services/storage_service.dart';

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.hitTestable().evaluate().isNotEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('Did not find $finder');
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await waitFor(tester, finder);
  await tester.tap(finder.hitTestable().first);
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> saveForm(WidgetTester tester, String label) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 350));
  final button = find.text(label);
  await tester.scrollUntilVisible(
    button,
    180,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tap(tester, button);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const adminEmail = String.fromEnvironment('E2E_ADMIN_EMAIL');
  const adminPassword = String.fromEnvironment('E2E_ADMIN_PASSWORD');
  const userEmail = String.fromEnvironment('E2E_USER_EMAIL');
  const userPassword = String.fromEnvironment('E2E_USER_PASSWORD');

  testWidgets('real API: role visibility and admin artwork CRUD', (
    tester,
  ) async {
    expect(
      [adminEmail, adminPassword, userEmail, userPassword],
      everyElement(isNotEmpty),
      reason: 'Provide dedicated local test accounts with --dart-define.',
    );
    final storage = StorageService();
    final oldToken = await storage.getToken();
    final oldUser = await storage.getUserData();
    await storage.clearAll();
    final base = Uri.parse(ApiService.baseUrl);
    final api = ApiService();
    final title = 'E2E artwork ${DateTime.now().microsecondsSinceEpoch}';
    final updated = '$title edited';
    final artworkPath = '/api/v1/artworks/';

    Future<List<dynamic>> persisted(String query) async {
      final response = await http
          .get(base.resolve(artworkPath).replace(queryParameters: {'q': query}))
          .timeout(const Duration(seconds: 10));
      expect(response.statusCode, 200);
      return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    }

    addTearDown(() async {
      try {
        final leftovers = await persisted(title);
        if (leftovers.isNotEmpty) {
          await api.login(email: adminEmail, password: adminPassword);
          for (final item in leftovers) {
            if (item['title'] == title || item['title'] == updated) {
              await api.deleteArtwork(item['id'] as int);
            }
          }
        }
      } finally {
        await storage.clearAll();
        if (oldToken != null) await storage.saveToken(oldToken);
        if (oldUser != null) await storage.saveUserData(oldUser);
      }
    });

    Future<void> login(String email, String password) async {
      await tap(tester, find.text('Giriş'));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), email);
      await tester.enterText(fields.at(1), password);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 350));
      final button = find.widgetWithText(ElevatedButton, 'Giriş Yap');
      await tester.ensureVisible(button);
      await tap(tester, button);
      await waitFor(tester, find.text('Profil'));
    }

    await tester.pumpWidget(const app.MichelangelosAtelierApp());
    await login(userEmail, userPassword);
    expect(find.text('Yönetim'), findsNothing);
    await tap(tester, find.text('Profil'));
    await tap(tester, find.text('Oturumu Kapat'));
    await login(adminEmail, adminPassword);
    await tap(tester, find.text('Yönetim'));
    await tap(tester, find.text('Yeni Eser'));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), title);
    await tester.enterText(fields.at(1), 'Test Artist');
    await tester.enterText(fields.at(2), '1504');
    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'https://example.com/test.jpg');
    final category = find.byType(DropdownButtonFormField<int>);
    expect(tester.state<FormFieldState<int>>(category).value, isNotNull);
    await saveForm(tester, 'Eseri Galeriye Ekle');

    await waitFor(tester, find.text('Yönetici Paneli'));
    final search = find.descendant(
      of: find.byType(AdminDashboardScreen),
      matching: find.byType(TextField),
    );
    await waitFor(tester, search);
    await tester.enterText(search, title);
    FocusManager.instance.primaryFocus?.unfocus();
    await waitFor(tester, find.text(title));
    final created = (await persisted(title)).single as Map<String, dynamic>;
    final id = created['id'] as int;
    expect(created['year'], 1504);

    await tap(tester, find.byTooltip('Düzenle'));
    await tester.enterText(fields.at(0), updated);
    await saveForm(tester, 'Değişiklikleri Kaydet');
    await waitFor(tester, find.text('Yönetici Paneli'));
    await waitFor(tester, find.text(updated));
    final read = await http.get(base.resolve('$artworkPath$id'));
    expect(read.statusCode, 200);
    expect(jsonDecode(utf8.decode(read.bodyBytes))['title'], updated);

    await tap(tester, find.byTooltip('Sil'));
    await tap(tester, find.text('Vazgeç'));
    await waitFor(tester, find.text(updated));
    expect(await persisted(title), hasLength(1));

    await tap(tester, find.byTooltip('Sil'));
    await tap(tester, find.text('Kalıcı Olarak Sil'));
    await tester.pumpAndSettle();
    expect(find.text(updated), findsNothing);
    expect(await persisted(title), isEmpty);
    final deleted = await http.get(base.resolve('$artworkPath$id'));
    expect(deleted.statusCode, 404);
  });
}
