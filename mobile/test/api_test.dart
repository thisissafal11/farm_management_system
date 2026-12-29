import 'package:farm_management_system/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'Expired sessions are cleared, permission denials preserve login',
    () async {
      var expired = false;
      final api =
          Api(
              client: MockClient((request) async {
                final body = request.url.path.endsWith('tasks')
                    ? '{"message":"Read-only farm access"}'
                    : '{"status":403}';
                return http.Response(
                  body,
                  403,
                  headers: {'content-type': 'application/json'},
                );
              }),
            )
            ..email = 'a@example.test'
            ..onExpired = () {
              expired = true;
            };
      addTearDown(api.close);
      await expectLater(
        api.request('POST', 'farms/1/tasks', {}),
        throwsA(isA<ApiError>()),
      );
      expect(expired, isFalse);
      await expectLater(
        api.request('POST', 'farms/1/fields', {}),
        throwsA(isA<ApiError>()),
      );
      expect(expired, isTrue);
      expect(api.email, isNull);
    },
  );
}
