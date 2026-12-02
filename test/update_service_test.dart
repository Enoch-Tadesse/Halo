import 'package:flutter_test/flutter_test.dart';
import 'package:ta_clock/services/update_service.dart';

void main() {
  test('compareVersions handles v-prefix, lengths, and build suffixes', () {
    expect(UpdateService.compareVersions('v1.0.1', '1.0.0'), greaterThan(0));
    expect(UpdateService.compareVersions('v1.10.0', '1.9.9'), greaterThan(0));
    expect(UpdateService.compareVersions('v1', '1.0.0'), 0);
    expect(UpdateService.compareVersions('1.0.0+5', '1.0.0'), 0);
    expect(UpdateService.compareVersions('v0.9.0', '1.0.0'), lessThan(0));
  });
}
