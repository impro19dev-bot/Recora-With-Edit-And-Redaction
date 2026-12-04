import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sh_rec/services/ad_service.dart';

Map<String, dynamic> _settings(String json) {
  final d = jsonDecode(json) as Map<String, dynamic>;
  final root = d['ads'] is Map ? d['ads'] as Map<String, dynamic> : d;
  return Map<String, dynamic>.from(root['settings'] as Map);
}

void main() {
  final service = AdService.instance;

  test(
    'Facebook (declares tracking, no ATT in this app) is stripped everywhere',
    () {
      const raw = '''{
      "facebook": {"interIds": ["x"]},
      "settings": {
        "openads": "facebook",
        "banners": ["facebook", "admob"],
        "inters": ["facebook"],
        "natives": ["facebook", "false"],
        "rewards": ["admob", "facebook", "ironsource"]
      }
    }''';
      final s = _settings(service.sanitizeConfig(raw));
      expect(s['openads'], 'false');
      expect(s['banners'], ['admob']);
      expect(s['inters'], isEmpty);
      expect(s['natives'], ['false']);
      expect(s['rewards'], ['admob', 'ironsource']);
    },
  );

  test('works for the { "ads": {...} } wrapper too', () {
    const raw =
        '{"ads":{"settings":{"openads":"admob","inters":["facebook","admob"],'
        '"rewards":["admob"],"banners":["false"],"natives":["false"]}}}';
    final s = _settings(service.sanitizeConfig(raw));
    expect(s['inters'], ['admob']);
    expect(s['openads'], 'admob');
  });

  test('allowed networks and unrelated keys are untouched', () {
    const raw =
        '{"admob":{"a":1},"settings":{"openads":"admob","inters":["admob","ironsource"],'
        '"rewards":["applovin"],"banners":["false"],"natives":["false"]}}';
    final out = jsonDecode(service.sanitizeConfig(raw)) as Map<String, dynamic>;
    expect(out['admob'], {'a': 1});
    final s = out['settings'] as Map;
    expect(s['inters'], ['admob', 'ironsource']);
    expect(s['rewards'], ['applovin']);
  });

  test('malformed input never throws and is returned as-is', () {
    expect(service.sanitizeConfig('not json'), 'not json');
    expect(service.sanitizeConfig('[1,2]'), '[1,2]');
    expect(service.sanitizeConfig('{"x":1}'), '{"x":1}');
  });
}
