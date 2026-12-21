import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/services/uuid_local.dart';

void main() {
  test('genererUuid produit un UUID v4 valide et différent à chaque appel', () {
    final motif = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );

    final identifiants = {for (var i = 0; i < 50; i++) genererUuid()};

    expect(identifiants.length, 50);
    expect(identifiants.every(motif.hasMatch), isTrue);
  });
}
