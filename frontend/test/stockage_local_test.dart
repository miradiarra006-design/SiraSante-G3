import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/services/stockage_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('la file d\'attente garde une consultation une seule fois par uuid', () async {
    final stockage = StockageLocal();

    await stockage.ajouterALaFile({'uuid': 'a', 'motif': 'Fièvre'});
    await stockage.ajouterALaFile({'uuid': 'a', 'motif': 'Toux'});
    await stockage.ajouterALaFile({'uuid': 'b', 'motif': 'Maux de tête'});

    final file = await stockage.fileAttente();

    expect(file.length, 2);
    expect(file.first['motif'], 'Toux');
  });

  test('on peut vider la file après synchronisation', () async {
    final stockage = StockageLocal();

    await stockage.ajouterALaFile({'uuid': 'a'});
    await stockage.remplacerFileAttente([]);

    expect(await stockage.fileAttente(), isEmpty);
  });

  test('les patients déjà consultés se retrouvent par téléphone', () async {
    final stockage = StockageLocal();

    await stockage.memoriserPatients([
      {'id': '1', 'nom': 'Diarra', 'telephone': '76123456'},
      {'id': '2', 'nom': 'Keita', 'telephone': '70000001'},
    ]);

    final trouves = await stockage.patientsParTelephone('76123456');

    expect(trouves.length, 1);
    expect(trouves.first['nom'], 'Diarra');
    expect(await stockage.patientsParTelephone('00000000'), isEmpty);
  });
}
