import 'package:flutter_test/flutter_test.dart';

import 'package:heat_slide/theme.dart';

void main() {
  test('lava palette is defined', () {
    expect(HS.lava, isNotNull);
    expect(HS.obsidian, isNotNull);
  });
}
