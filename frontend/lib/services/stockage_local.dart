import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Stockage sur l'appareil pour le mode hors ligne (US07).
///
/// - la file d'attente des consultations saisies sans réseau ;
/// - les patients déjà consultés, pour les retrouver sans réseau.
///
/// Fonctionne sur Android comme sur le navigateur web (Flutter Web).
class StockageLocal {
  static const String _cleFile = 'file_attente_consultations';
  static const String _clePatients = 'patients_connus';

  Future<List<Map<String, dynamic>>> fileAttente() async {
    final prefs = await SharedPreferences.getInstance();
    final texte = prefs.getString(_cleFile);

    if (texte == null || texte.isEmpty) return [];

    try {
      final contenu = jsonDecode(texte);

      if (contenu is List) {
        return contenu
            .whereType<Map>()
            .map((element) => Map<String, dynamic>.from(element))
            .toList();
      }
    } catch (_) {
      // Contenu illisible : on repart d'une file vide plutôt que de bloquer.
    }

    return [];
  }

  Future<void> remplacerFileAttente(List<Map<String, dynamic>> liste) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_cleFile, jsonEncode(liste));
  }

  /// Ajoute une consultation à la file ; un même uuid n'y figure qu'une fois.
  Future<void> ajouterALaFile(Map<String, dynamic> consultation) async {
    final liste = await fileAttente();

    liste.removeWhere((element) => element['uuid'] == consultation['uuid']);
    liste.add(consultation);

    await remplacerFileAttente(liste);
  }

  Future<void> memoriserPatients(List<Map<String, String>> patients) async {
    if (patients.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final connus = await _patientsConnus(prefs);

    for (final patient in patients) {
      final id = patient['id'];

      if (id != null) connus[id] = patient;
    }

    await prefs.setString(_clePatients, jsonEncode(connus));
  }

  Future<List<Map<String, String>>> patientsParTelephone(
    String telephone,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final connus = await _patientsConnus(prefs);

    return connus.values
        .where((patient) => patient['telephone'] == telephone)
        .toList();
  }

  Future<Map<String, Map<String, String>>> _patientsConnus(
    SharedPreferences prefs,
  ) async {
    final texte = prefs.getString(_clePatients);
    final resultat = <String, Map<String, String>>{};

    if (texte == null || texte.isEmpty) return resultat;

    try {
      final contenu = jsonDecode(texte);

      if (contenu is Map) {
        contenu.forEach((cle, valeur) {
          if (valeur is Map) {
            resultat['$cle'] = valeur.map(
              (nom, contenuChamp) => MapEntry('$nom', '$contenuChamp'),
            );
          }
        });
      }
    } catch (_) {
      // Cache illisible : il sera reconstruit à la prochaine recherche.
    }

    return resultat;
  }
}
