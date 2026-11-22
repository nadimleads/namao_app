import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/features/settings/support_card.dart';

void main() {
  test('support email: subject, name and engine version', () {
    final (subject, body) = SupportCard.compose(SupportKind.bug, ' Rafi ', ' It froze on 720p ', '2026.10.26');
    expect(subject, 'Namao: Bug report');
    expect(body, startsWith('It froze on 720p\n\n— Rafi\n\n---\nSent from Namao, Engine 2026.10.26'));
  });

  test('support email without a name', () {
    final (subject, body) = SupportCard.compose(SupportKind.idea, '', 'Dark mode please', null);
    expect(subject, 'Namao: Feature idea');
    expect(body, 'Dark mode please\n\n---\nSent from Namao');
  });
}
