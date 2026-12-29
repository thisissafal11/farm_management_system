import 'dart:convert';
import 'package:farm_management_system/api.dart';
import 'package:farm_management_system/editor.dart';
import 'package:farm_management_system/modules.dart';
import 'package:farm_management_system/records.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response jsonResponse(Object body, {int code = 200}) => http.Response(
  jsonEncode(body),
  code,
  headers: {'content-type': 'application/json'},
);

void main() {
  testWidgets('Viewer can inspect records without write controls', (
    tester,
  ) async {
    final api = Api(
      client: MockClient((req) async {
        expect(req.url.path, '/api/v2/farms/8/fields');
        return jsonResponse([
          {'name': 'Terrace', 'id': 3, 'area': '1.500', 'soilType': 'Clay'},
        ]);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Records(api, {'id': 8, 'role': 'VIEWER'}, modules['fields']!),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Terrace'), findsOneWidget);
    expect(find.text('Add field'), findsNothing);
    await tester.tap(find.text('Terrace'));
    await tester.pumpAndSettle();
    expect(find.text('View field'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.byTooltip('Delete'), findsNothing);
  });

  testWidgets(
    'Record form keeps input on conflict and submits only editable fields',
    (tester) async {
      final api = Api(
        client: MockClient((req) async {
          expect(req.method, 'PUT');
          expect(req.url.path, '/api/v2/farms/8/fields/3');
          expect(jsonDecode(req.body), {
            'name': 'West',
            'area': '1.250',
            'soilType': 'Clay',
          });
          return jsonResponse({'message': 'Record is linked.'}, code: 409);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Editor(
            api,
            modules['fields']!,
            farm: 8,
            record: {
              'id': 3,
              'name': 'East',
              'area': '1.250',
              'soilType': 'Clay',
              'farmId': 8,
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'West');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Record is linked.'), findsOneWidget);
      expect(find.text('West'), findsOneWidget);
    },
  );

  testWidgets('Crop entry guides users to create the required field', (
    tester,
  ) async {
    final api = Api(client: MockClient((req) async => jsonResponse([])));
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(home: Editor(api, modules['crops']!, farm: 8)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add a field first'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('Every module has a usable create form on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = Api(
      client: MockClient(
        (req) async => jsonResponse([
          {'id': 1, 'name': 'East', 'title': 'Daily check'},
        ]),
      ),
    );
    addTearDown(api.close);
    for (final m in modules.values) {
      await tester.pumpWidget(
        MaterialApp(home: Editor(api, m, key: ValueKey(m.path), farm: 1)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add ${m.singular}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
