import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mdmpi_mobile_app/base/utils/android_sdk.dart';
import 'package:mdmpi_mobile_app/base/utils/update_check.dart';

void main() {
  group('compareVersions', () {
    test('compares each part as a number', () {
      expect(BUpdateCheck.isNewer('1.1.127', '1.1.126'), isTrue);
      expect(BUpdateCheck.isNewer('1.1.100', '1.1.99'), isTrue);
      expect(BUpdateCheck.isNewer('1.2.0', '1.1.200'), isTrue);
      expect(BUpdateCheck.isNewer('1.1.126', '1.1.126'), isFalse);
      expect(BUpdateCheck.isNewer('1.1.125', '1.1.126'), isFalse);
    });

    test('ignores a leading v, a +suffix and missing parts', () {
      expect(BUpdateCheck.compareVersions('v1.1.126+sms', '1.1.126'), 0);
      expect(BUpdateCheck.compareVersions('1.1', '1.1.0'), 0);
      expect(BUpdateCheck.isNewer('v1.1.127+sms', '1.1.126'), isTrue);
    });
  });

  group('tags', () {
    test('reads the version and suffix', () {
      expect(BUpdateCheck.versionOfTag('v1.1.127'), '1.1.127');
      expect(BUpdateCheck.versionOfTag('v1.1.127+sms'), '1.1.127');
      expect(BUpdateCheck.suffixOfTag('v1.1.127+sms'), 'sms');
      expect(BUpdateCheck.suffixOfTag('v1.1.127'), isNull);
      expect(BUpdateCheck.versionOfTag('nightly'), isNull);
    });

    test('release page encodes the +', () {
      expect(BUpdateCheck.releasePageUrl('v1.1.127+sms'),
          'https://github.com/strugz/mdmpi_mobile_app/releases/tag/v1.1.127%2Bsms');
    });

    test('reads the tag from a releases/latest redirect', () {
      expect(
          BUpdateCheck.tagFromLocation(
              'https://github.com/strugz/mdmpi_mobile_app/releases/tag/v1.1.127'),
          'v1.1.127');
      expect(BUpdateCheck.tagFromLocation('https://github.com/x'), isNull);
    });

    test('picks the newest +sms release, skipping drafts and +test', () {
      final release = BUpdateCheck.newestSms([
        {'tag_name': 'v1.1.127', 'draft': false},
        {'tag_name': 'v1.1.128+sms', 'draft': true},
        {'tag_name': 'v1.1.126+test', 'draft': false},
        {'tag_name': 'v1.1.125+sms', 'draft': false},
        {'tag_name': 'v1.1.126+sms', 'draft': false},
        'junk',
      ]);
      expect(
          release, const AppRelease(version: '1.1.126', tag: 'v1.1.126+sms'));
      expect(BUpdateCheck.newestSms([]), isNull);
    });
  });

  group('recommendedFor', () {
    test('Android 11 and below get the SMS build', () {
      expect(ReleaseBuild.recommendedFor(29), ReleaseBuild.sms);
      expect(ReleaseBuild.recommendedFor(30), ReleaseBuild.sms);
      expect(ReleaseBuild.recommendedFor(31), ReleaseBuild.regular);
      expect(ReleaseBuild.recommendedFor(null), isNull);
    });

    test('labels the Android version', () {
      expect(BAndroidSdk.label(30), 'Android 11');
      expect(BAndroidSdk.label(34), 'Android 14');
      expect(BAndroidSdk.label(99), 'Android (API 99)');
    });
  });

  group('latest', () {
    test('regular reads the redirect without following it', () async {
      late http.BaseRequest seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response('', 302, headers: {
          'location':
              'https://github.com/strugz/mdmpi_mobile_app/releases/tag/v1.1.127'
        });
      });
      final result =
          await BUpdateCheck(client: client).latest(ReleaseBuild.regular);
      expect(
          result.value, const AppRelease(version: '1.1.127', tag: 'v1.1.127'));
      expect(seen.url.path, endsWith('/releases/latest'));
    });

    test('sms reads the API release list', () async {
      final client = MockClient((request) async {
        expect(request.url.host, 'api.github.com');
        return http.Response(
            jsonEncode([
              {'tag_name': 'v1.1.127', 'draft': false},
              {'tag_name': 'v1.1.127+sms', 'draft': false},
            ]),
            200);
      });
      final result =
          await BUpdateCheck(client: client).latest(ReleaseBuild.sms);
      expect(result.value.tag, 'v1.1.127+sms');
    });

    test('fails quietly on errors', () async {
      final down = MockClient((_) async => throw Exception('offline'));
      expect(
          (await BUpdateCheck(client: down).latest(ReleaseBuild.regular))
              .isFailure,
          isTrue);
      final limited = MockClient((_) async => http.Response('{}', 403));
      expect(
          (await BUpdateCheck(client: limited).latest(ReleaseBuild.sms))
              .isFailure,
          isTrue);
    });
  });
}
