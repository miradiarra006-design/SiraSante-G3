import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'utilisateur_service.dart';

class PharmacieService {
  final UtilisateurService utilisateurService;

  PharmacieService(this.utilisateurService);

  String get baseUrl => UtilisateurService.baseUrl;

  Map<String, String> get headers => utilisateurService.headers;

  static const Duration _delai = Duration(seconds: 15);

  // ==========================================
  // OUTILS HTTP
  // ==========================================

  Future<http.Response> _get(String chemin) async {
    try {
      return await http
          .get(
            Uri.parse('$baseUrl$chemin'),
            headers: headers,
          )
          .timeout(_delai);
    } on TimeoutException {
      throw Exception(
        'Le serveur ne répond pas. Vérifiez que Django est démarré.',
      );
    } catch (e) {
      throw Exception('Erreur de connexion au serveur : $e');
    }
  }

  Future<http.Response> _post(
    String chemin,
    Map<String, dynamic> donnees,
  ) async {
    try {
      return await http
          .post(
            Uri.parse('$baseUrl$chemin'),
            headers: headers,
            body: jsonEncode(donnees),
          )
          .timeout(_delai);
    } on TimeoutException {
      throw Exception(
        'Le serveur ne répond pas. Vérifiez que Django est démarré.',
      );
    } catch (e) {
      throw Exception('Erreur de connexion au serveur : $e');
    }
  }

  List<dynamic> _lireListe(http.Response response) {
    try {
      final resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (resultat is List) {
        return resultat;
      }

      throw Exception(
        'Le serveur a renvoyé un format de données inattendu.',
      );
    } catch (e) {
      if (e is FormatException) {
        throw Exception('Réponse JSON invalide : ${e.message}');
      }
      rethrow;
    }
  }

  String _messageErreur(http.Response response) {
    final contenu = utf8.decode(response.bodyBytes);

    if (contenu.isEmpty) {
      return 'Aucun détail fourni par le serveur.';
    }

    try {
      final resultat = jsonDecode(contenu);

      if (resultat is Map) {
        if (resultat['detail'] != null) {
          return resultat['detail'].toString();
        }

        return resultat.entries
            .map((e) => '${e.key} : ${e.value}')
            .join('\n');
      }

      return resultat.toString();
    } catch (_) {
      return contenu;
    }
  }

  Exception _erreurHttp(
    String operation,
    http.Response response,
  ) {
    return Exception(
      '$operation\n'
      'Code HTTP : ${response.statusCode}\n'
      '${_messageErreur(response)}',
    );
  }

  // ==========================================
  // MÉDICAMENTS - US08
  // ==========================================

  Future<List<dynamic>> obtenirMedicaments() async {
    final response = await _get('/pharmacie/medicaments/');

    if (response.statusCode == 200) {
      return _lireListe(response);
    }

    throw _erreurHttp(
      'Impossible de charger les médicaments.',
      response,
    );
  }

  Future<void> creerMedicament(
    Map<String, dynamic> donnees,
  ) async {
    final response = await _post(
      '/pharmacie/medicaments/',
      donnees,
    );

    if (response.statusCode != 201) {
      throw _erreurHttp(
        'Erreur de création du médicament.',
        response,
      );
    }
  }

  // ==========================================
  // FOURNISSEURS - US08
  // ==========================================

  Future<List<dynamic>> obtenirFournisseurs() async {
    final response = await _get('/pharmacie/fournisseurs/');

    if (response.statusCode == 200) {
      return _lireListe(response);
    }

    throw _erreurHttp(
      'Impossible de charger les fournisseurs.',
      response,
    );
  }

  Future<void> creerFournisseur(
    Map<String, dynamic> donnees,
  ) async {
    final response = await _post(
      '/pharmacie/fournisseurs/',
      donnees,
    );

    if (response.statusCode != 201) {
      throw _erreurHttp(
        'Erreur de création du fournisseur.',
        response,
      );
    }
  }

  // ==========================================
  // COMMANDES - US08
  // ==========================================

  Future<List<dynamic>> obtenirCommandes() async {
    final response = await _get('/pharmacie/commandes/');

    if (response.statusCode == 200) {
      return _lireListe(response);
    }

    throw _erreurHttp(
      'Impossible de charger les commandes.',
      response,
    );
  }

  Future<void> creerCommande(
    Map<String, dynamic> donnees,
  ) async {
    final response = await _post(
      '/pharmacie/commandes/',
      donnees,
    );

    if (response.statusCode != 201) {
      throw _erreurHttp(
        'Erreur de création de la commande.',
        response,
      );
    }
  }

  // ==========================================
  // RÉCEPTIONS - US09
  // ==========================================

  Future<List<dynamic>> obtenirReceptions() async {
    final response = await _get('/pharmacie/receptions/');

    if (response.statusCode == 200) {
      return _lireListe(response);
    }

    throw _erreurHttp(
      'Impossible de charger les réceptions.',
      response,
    );
  }

  Future<void> enregistrerReception(
    Map<String, dynamic> donnees,
  ) async {
    final response = await _post(
      '/pharmacie/receptions/',
      donnees,
    );

    if (response.statusCode != 201) {
      throw _erreurHttp(
        'Erreur lors de la réception.',
        response,
      );
    }
  }

  // ==========================================
  // STOCK - US09
  // ==========================================

  Future<List<dynamic>> obtenirStock() async {
    final response = await _get('/pharmacie/stock/');

    if (response.statusCode == 200) {
      return _lireListe(response);
    }

    throw _erreurHttp(
      'Impossible de charger le stock.',
      response,
    );
  }
  // ==========================================
  // PRÉLÈVEMENT FEFO - US10
  // ==========================================

  Future<Map<String, dynamic>> preleverFEFO({
    required int medicamentId,
    required int quantite,
  }) async {
    final response = await _post(
      '/pharmacie/prelevements/',
      {
        'medicament_id': medicamentId,
        'quantite': quantite,
      },
    );

    if (response.statusCode == 200) {
      final resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (resultat is Map<String, dynamic>) {
        return resultat;
      }

      throw Exception(
        'Format de réponse inattendu après le prélèvement.',
      );
    }

    throw _erreurHttp(
      'Erreur lors du prélèvement FEFO.',
      response,
    );
  }


    Future<void> validerCommande(int commandeId) async {
    final response = await _post(
      '/pharmacie/commandes/$commandeId/valider/',
      {},
    );

    if (response.statusCode != 200) {
      throw _erreurHttp(
        'Erreur lors de la validation de la commande.',
        response,
      );
    }
  }

    // ==========================================
  // DELIVRANCES - US11
  // ==========================================

  Future<List<dynamic>> obtenirDelivrances() async {
    final response = await _get('/pharmacie/delivrances/');

    if (response.statusCode == 200) {
      return _lireListe(response);
    }

    throw _erreurHttp(
      'Impossible de charger les délivrances.',
      response,
    );
  }

  Future<Map<String, dynamic>> enregistrerDelivrance(
    Map<String, dynamic> donnees,
  ) async {
    final response = await _post(
      '/pharmacie/delivrances/',
      donnees,
    );

    if (response.statusCode == 201) {
      final resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (resultat is Map<String, dynamic>) {
        return resultat;
      }

      throw Exception(
        'Format de réponse inattendu après la délivrance.',
      );
    }

    throw _erreurHttp(
      'Erreur lors de l’enregistrement de la délivrance.',
      response,
    );
  }
}