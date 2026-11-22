import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/features/files/file_labels.dart';

void main() {
  test('sizes', () {
    expect(formatSize(500), '1 KB');
    expect(formatSize(14953472), '14.3 MB');
    expect(formatSize(3 * 1024 * 1024 * 1024), '3.00 GB');
  });

  test('dates', () {
    final now = DateTime(2026, 11, 13, 10);
    expect(formatDate(DateTime(2026, 11, 13, 1), now), 'Today');
    expect(formatDate(DateTime(2026, 11, 12, 23), now), 'Yesterday');
    expect(formatDate(DateTime(2026, 3, 5), now), '5 Mar');
    expect(formatDate(DateTime(2025, 12, 31), now), '31 Dec 2025');
  });

  test('lengths', () {
    expect(formatDuration(const Duration(seconds: 195)), '3:15');
    expect(formatDuration(const Duration(seconds: 3725)), '1:02:05');
  });
}
