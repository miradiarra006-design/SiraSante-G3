import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'utilisateur_service.dart';

import 'dart:typed_data';

/// Erreur lisible par l'utilisateur. `reseau` vaut vrai quand le serveur
/// est injoignable (coupure Internet ou serveur éteint) : l'appelant peut
/// alors enregistrer l'opération en local (mode hors ligne).
class ErreurActivite implements Exception {
  final String message;
  final bool reseau;

  const ErreurActivite(this.message, {this.reseau = false});

  @override
  String toString() => message;
}

/// Appels API des modules caisse, assurances et consultations.
///
/// Réutilise l'authentification de [UtilisateurService] : le service reste
/// la seule source de l'identité de l'utilisateur connecté.
class ActiviteService {
  final UtilisateurService base;

  ActiviteService(this.base);

  static const Duration _delai = Duration(seconds: 15);

  Future<http.Response> _appeler(
    String methode,
    String chemin, {
    Object? corps,
  }) async {
    final uri = Uri.parse('${UtilisateurService.baseUrl}$chemin');

    try {
      switch (methode) {
        case 'POST':
          return await http
              .post(uri, headers: base.headers, body: jsonEncode(corps ?? {}))
              .timeout(_delai);
        case 'PATCH':
          return await http
              .patch(uri, headers: base.headers, body: jsonEncode(corps ?? {}))
              .timeout(_delai);
        default:
          return await http.get(uri, headers: base.headers).timeout(_delai);
      }
    } on TimeoutException {
      throw const ErreurActivite('Le serveur ne répond pas.', reseau: true);
    } catch (_) {
      throw const ErreurActivite(
        'Connexion au serveur impossible.',
        reseau: true,
      );
    }
  }

  dynamic _json(http.Response reponse) {
    if (reponse.bodyBytes.isEmpty) return null;

    try {
      return jsonDecode(utf8.decode(reponse.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  /// Transforme une réponse d'erreur de Django en message lisible.
  String _message(http.Response reponse) {
    if (reponse.statusCode == 401) {
      return 'Votre session a expiré. Reconnectez-vous.';
    }

    if (reponse.statusCode == 403) {
      final corps = _json(reponse);

      if (corps is Map && corps['detail'] != null) {
        return corps['detail'].toString();
      }

      return "Votre rôle ne permet pas cette action.";
    }

    final corps = _json(reponse);

    if (corps is Map) {
      final morceaux = <String>[];

      corps.forEach((cle, valeur) {
        final texte = valeur is List ? valeur.join(' ') : valeur.toString();

        morceaux.add(
          cle == 'detail' || cle == 'non_field_errors'
              ? texte
              : '$cle : $texte',
        );
      });

      if (morceaux.isNotEmpty) return morceaux.join('\n');
    }

    return 'Erreur ${reponse.statusCode}.';
  }

  Map<String, dynamic> _objet(http.Response reponse, List<int> succes) {
    if (!succes.contains(reponse.statusCode)) {
      throw ErreurActivite(_message(reponse));
    }

    final corps = _json(reponse);

    return corps is Map<String, dynamic> ? corps : <String, dynamic>{};
  }

  List<Map<String, dynamic>> _liste(http.Response reponse) {
    if (reponse.statusCode != 200) {
      throw ErreurActivite(_message(reponse));
    }

    final corps = _json(reponse);

    if (corps is! List) return [];

    return corps
        .whereType<Map>()
        .map((element) => Map<String, dynamic>.from(element))
        .toList();
  }

  // ==========================================
  // US12 : TICKETS
  // ==========================================

  /// Crée un ticket. [service] : CONSULTATION, CPN ou VACCINATION.
  Future<Map<String, dynamic>> creerTicket(
    int patientId,
    String service,
  ) async {
    final reponse = await _appeler(
      'POST',
      '/tickets/',
      corps: {'patient': patientId, 'service': service},
    );

    return _objet(reponse, [201]);
  }

  Future<List<Map<String, dynamic>>> listerTickets({
    int? patientId,
    String? statut,
  }) async {
    final filtres = <String>[
      if (patientId != null) 'patient=$patientId',
      if (statut != null) 'statut=$statut',
    ];

    final requete = filtres.isEmpty ? '' : '?${filtres.join('&')}';

    return _liste(await _appeler('GET', '/tickets/$requete'));
  }

  // ==========================================
  // RECHERCHE DES PATIENTS POUR LA CAISSE
  // ==========================================

  Future<List<Map<String, dynamic>>> rechercherPatients(
    String recherche,
  ) async {
    final terme = recherche.trim();

    if (terme.isEmpty) return [];

    final requete = Uri.encodeQueryComponent(terme);

    final reponse = await _appeler('GET', '/patients/recherche/?q=$requete');

    return _liste(reponse);
  }
  // ==========================================
  // US18 : RAPPORTS FINANCIERS
  // ==========================================

  /// Génère et récupère le rapport financier mensuel au format PDF.
  Future<Uint8List> genererRapportFinancier(int mois, int annee) async {
    final uri = Uri.parse(
      '${UtilisateurService.baseUrl}/rapports-financiers/generer/'
      '?mois=$mois&annee=$annee',
    );

    try {
      final reponse = await http
          .get(uri, headers: base.headers)
          .timeout(_delai);

      if (reponse.statusCode != 200) {
        throw ErreurActivite(_message(reponse));
      }

      final type = reponse.headers['content-type'] ?? '';

      if (!type.contains('application/pdf')) {
        throw const ErreurActivite(
          'Le serveur n’a pas retourné un document PDF valide.',
        );
      }

      return reponse.bodyBytes;
    } on TimeoutException {
      throw const ErreurActivite('Le serveur ne répond pas.', reseau: true);
    } on ErreurActivite {
      rethrow;
    } catch (_) {
      throw const ErreurActivite(
        'Impossible de télécharger le rapport.',
        reseau: true,
      );
    }
  }

  Future<Uint8List> genererRapportFinancierAnnuel(int annee) async {
    final uri = Uri.parse(
      '${UtilisateurService.baseUrl}/rapports-financiers/generer-annuel/'
      '?annee=$annee',
    );

    try {
      final reponse = await http
          .get(uri, headers: base.headers)
          .timeout(_delai);

      if (reponse.statusCode != 200) {
        throw ErreurActivite(_message(reponse));
      }

      final type = reponse.headers['content-type'] ?? '';

      if (!type.contains('application/pdf')) {
        throw const ErreurActivite(
          'Le serveur n’a pas retourné un document PDF valide.',
        );
      }

      return reponse.bodyBytes;
    } on TimeoutException {
      throw const ErreurActivite('Le serveur ne répond pas.', reseau: true);
    } on ErreurActivite {
      rethrow;
    } catch (_) {
      throw const ErreurActivite(
        'Impossible de télécharger le rapport annuel.',
        reseau: true,
      );
    }
  }

  // ==========================================
  // GESTION DES SESSIONS DE CAISSE
  // ==========================================

  // Récupérer toutes les sessions, y compris les anciennes.
  Future<List<Map<String, dynamic>>> listerSessions() async {
    return _liste(await _appeler('GET', '/sessions/'));
  }

  // Ouvrir une nouvelle session avec un solde initial de zéro.
  Future<Map<String, dynamic>> ouvrirSession({int soldeInitial = 0}) async {
    final reponse = await _appeler(
      'POST',
      '/sessions/',
      corps: {'soldeInitial': soldeInitial},
    );

    return _objet(reponse, [201]);
  }

  // Enregistrer une entrée d'argent.
  Future<Map<String, dynamic>> enregistrerEntree(
    int sessionId,
    int montant,
    String motif,
  ) async {
    final reponse = await _appeler(
      'POST',
      '/sessions/$sessionId/entree/',
      corps: {'montant': montant, 'motif': motif},
    );

    return _objet(reponse, [200, 201]);
  }

  // Enregistrer une sortie d'argent.
  Future<Map<String, dynamic>> enregistrerSortie(
    int sessionId,
    int montant,
    String motif,
  ) async {
    final reponse = await _appeler(
      'POST',
      '/sessions/$sessionId/sortie/',
      corps: {'montant': montant, 'motif': motif},
    );

    return _objet(reponse, [200, 201]);
  }

  // Récupérer les mouvements d'une session.
  Future<List<Map<String, dynamic>>> listerMouvements(int sessionId) async {
    return _liste(await _appeler('GET', '/sessions/$sessionId/mouvements/'));
  }

  // Clôturer une session.
  Future<Map<String, dynamic>> cloturerSession(
    int sessionId,
    int soldeFinalReel,
    String motifEcart,
  ) async {
    final reponse = await _appeler(
      'POST',
      '/sessions/$sessionId/cloturer/',
      corps: {'soldeFinalReel': soldeFinalReel, 'motifEcart': motifEcart},
    );

    return _objet(reponse, [200]);
  }
  // ==========================================
  // US13 : PAIEMENT
  // ==========================================

  /// Enregistre le paiement en espèces d'un ticket, pour son montant exact.
  Future<Map<String, dynamic>> payerTicket(int ticketId, int montant) async {
    final reponse = await _appeler(
      'POST',
      '/tickets/$ticketId/payer/',
      corps: {'montant': montant, 'mode': 'ESPECES'},
    );

    return _objet(reponse, [201]);
  }

  // ==========================================
  // US05 : ASSURANCE
  // ==========================================

  /// Statut de la dernière assurance du patient (AUCUNE si aucune).
  Future<Map<String, dynamic>> statutAssurance(int patientId) async {
    final reponse = await _appeler(
      'GET',
      '/patients/$patientId/assurance-statut/',
    );

    return _objet(reponse, [200]);
  }

  /// Enregistre une assurance ; le serveur la vérifie aussitôt.
  Future<Map<String, dynamic>> enregistrerAssurance(
    int patientId,
    Map<String, dynamic> donnees,
  ) async {
    final reponse = await _appeler(
      'POST',
      '/patients/$patientId/assurances/',
      corps: donnees,
    );

    return _objet(reponse, [201]);
  }

  // ==========================================
  // US06 : CONSULTATIONS
  // ==========================================

  /// Enregistre une consultation (date réelle, ticket payé obligatoire).
  Future<Map<String, dynamic>> creerConsultation(
    Map<String, dynamic> donnees,
  ) async {
    final reponse = await _appeler('POST', '/consultations/', corps: donnees);

    return _objet(reponse, [201]);
  }

  Future<List<Map<String, dynamic>>> listerConsultations(int patientId) async {
    return _liste(await _appeler('GET', '/consultations/?patient=$patientId'));
  }

  /// Valide une consultation : elle ne pourra plus être modifiée (RG10).
  Future<Map<String, dynamic>> validerConsultation(int id) async {
    final reponse = await _appeler('POST', '/consultations/$id/valider/');

    return _objet(reponse, [200]);
  }

  // ==========================================
  // US07 : SYNCHRONISATION HORS LIGNE
  // ==========================================

  /// Envoie au serveur les consultations saisies sans réseau.
  ///
  /// Renvoie un résultat par consultation : cree, mis_a_jour, ignore ou
  /// erreur (avec le détail). Renvoyer deux fois le même lot est sans risque.
  Future<List<Map<String, dynamic>>> synchroniserConsultations(
    List<Map<String, dynamic>> consultations,
  ) async {
    final reponse = await _appeler(
      'POST',
      '/consultations/synchroniser/',
      corps: {'consultations': consultations},
    );

    final corps = _objet(reponse, [200]);
    final resultats = corps['resultats'];

    if (resultats is! List) return [];

    return resultats
        .whereType<Map>()
        .map((element) => Map<String, dynamic>.from(element))
        .toList();
  }
}
