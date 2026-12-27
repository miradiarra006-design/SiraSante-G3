import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/profil.dart';

/// Erreur métier lisible par l'utilisateur.
class ErreurProfil implements Exception {
  final String message;
  final bool sansRole;

  const ErreurProfil(this.message, {this.sansRole = false});

  @override
  String toString() => message;
}

class UtilisateurService {
  static const String baseUrl = 'http://127.0.0.1:8080/api';

  static const Duration _delai = Duration(seconds: 15);

  String? _authToken;
  Profil? _profil;

  Profil? get profil => _profil;

  /// Définit les identifiants pour les prochaines requêtes.
  void definirAuthentification(String username, String password) {
    _authToken = base64Encode(
      utf8.encode('$username:$password'),
    );
  }

  /// Efface les informations de la session.
  void oublierProfil() {
    _authToken = null;
    _profil = null;
  }

  /// En-têtes HTTP communs.
  Map<String, String> get headers => {
        'Content-Type': 'application/json; charset=utf-8',
        if (_authToken != null)
          'Authorization': 'Basic $_authToken',
      };

  // ==========================================
  // PROFIL ET AUTHENTIFICATION
  // ==========================================

  Future<Profil> chargerProfil() async {
    final response = await _get(
      Uri.parse('$baseUrl/moi/'),
    );

    final corps = _lireJson(response);

    if (response.statusCode == 200) {
      final profil = Profil.depuisJson(corps);
      _profil = profil;
      return profil;
    }

    if (response.statusCode == 401) {
      throw const ErreurProfil(
        'Identifiant ou mot de passe incorrect.',
      );
    }

    if (response.statusCode == 403) {
      throw ErreurProfil(
        corps['detail']?.toString() ??
            "Ce compte n'a pas accès à l'application. "
                "Contactez l'administrateur.",
        sansRole: corps['code'] == 'sans_role',
      );
    }

    throw ErreurProfil(
      'Impossible de récupérer le profil '
      '(code ${response.statusCode}) : '
      '${_messageErreur(response)}',
    );
  }

  Future<Map<String, dynamic>> obtenirMonProfil() async {
    final response = await _get(
      Uri.parse('$baseUrl/utilisateurs/moi/'),
    );

    if (response.statusCode == 200) {
      return _lireJson(response);
    }

    throw Exception(
      'Impossible de récupérer mon profil '
      '(code ${response.statusCode}) : '
      '${_messageErreur(response)}',
    );
  }

  // ==========================================
  // UTILISATEURS
  // ==========================================

  Future<List<dynamic>> obtenirUtilisateurs() async {
    final response = await _get(
      Uri.parse('$baseUrl/utilisateurs/'),
    );

    if (response.statusCode == 200) {
      return jsonDecode(
        utf8.decode(response.bodyBytes),
      );
    }

    if (response.statusCode == 403) {
      throw const ErreurProfil(
        "Seul l'administrateur peut gérer les comptes.",
      );
    }

    throw Exception(
      'Impossible de charger les utilisateurs '
      '(code ${response.statusCode}) : '
      '${_messageErreur(response)}',
    );
  }

  Future<void> creerUtilisateur(
    Map<String, dynamic> donnees,
  ) async {
    final response = await _envoyer(
      'POST',
      Uri.parse('$baseUrl/utilisateurs/'),
      donnees,
    );

    if (response.statusCode != 201) {
      throw Exception(
        'Erreur de création : ${_messageErreur(response)}',
      );
    }
  }

  Future<void> modifierUtilisateur(
    int id,
    Map<String, dynamic> donnees,
  ) async {
    final response = await _envoyer(
      'PATCH',
      Uri.parse('$baseUrl/utilisateurs/$id/'),
      donnees,
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Erreur de modification : ${_messageErreur(response)}',
      );
    }
  }

  // ==========================================
  // PATIENTS
  // ==========================================

  Future<List<Map<String, String>>> rechercherPatients(
    String telephone,
  ) async {
    final uri = Uri.parse(
      '$baseUrl/patients/recherche/'
      '?telephone=${Uri.encodeQueryComponent(telephone)}',
    );

    final response = await _get(uri);

    if (response.statusCode == 200) {
      final List<dynamic> donnees = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      return donnees.map((patient) {
        return Map<String, String>.from(
          patient.map(
            (cle, valeur) => MapEntry(
              cle,
              valeur?.toString() ?? '',
            ),
          ),
        );
      }).toList();
    }

    if (response.statusCode == 403) {
      throw const ErreurProfil(
        "Votre rôle ne permet pas de rechercher un patient.",
      );
    }

    if (response.statusCode == 401) {
      throw const ErreurProfil(
        'Votre session a expiré. Reconnectez-vous.',
      );
    }

    throw Exception(
      'Erreur lors de la recherche '
      '(code ${response.statusCode}) : '
      '${_messageErreur(response)}',
    );
  }

  Future<List<dynamic>> obtenirPatients() async {
    final response = await _get(
      Uri.parse('$baseUrl/patients/'),
    );

    if (response.statusCode == 200) {
      return jsonDecode(
        utf8.decode(response.bodyBytes),
      );
    }

    throw Exception(
      'Impossible de charger les patients '
      '(code ${response.statusCode}) : '
      '${_messageErreur(response)}',
    );
  }

  Future<Map<String, dynamic>> obtenirDossierMedical(
    int id,
  ) async {
    final response = await _get(
      Uri.parse('$baseUrl/patients/$id/dossier/'),
    );

    if (response.statusCode == 200) {
      return _lireJson(response);
    }

    throw Exception(
      'Impossible de charger le dossier médical '
      '(code ${response.statusCode}) : '
      '${_messageErreur(response)}',
    );
  }

  Future<Map<String, dynamic>> enregistrerPatient(
    Map<String, dynamic> donnees,
  ) async {
    final response = await _envoyer(
      'POST',
      Uri.parse('$baseUrl/patients/enregistrer/'),
      donnees,
    );

    final resultat = _lireJson(response);

    if (response.statusCode == 201) {
      return resultat;
    }

    if (response.statusCode == 400) {
      throw Exception('Données invalides : $resultat');
    }

    if (response.statusCode == 403) {
      throw Exception(
        'Accès refusé : vous devez être agent d’accueil.',
      );
    }

    if (response.statusCode == 401) {
      throw Exception(
        'Votre session a expiré. Reconnectez-vous.',
      );
    }

    throw Exception(
      'Erreur lors de l’enregistrement '
      '(code ${response.statusCode}) : $resultat',
    );
  }

  // ==========================================
  // OUTILS RÉSEAU
  // ==========================================

  Future<http.Response> _get(Uri uri) async {
    try {
      return await http
          .get(uri, headers: headers)
          .timeout(_delai);
    } on TimeoutException {
      throw const ErreurProfil(
        'Le serveur ne répond pas. Vérifiez que Django est démarré.',
      );
    } on ErreurProfil {
      rethrow;
    } catch (e) {
      throw ErreurProfil(
        'Connexion au serveur impossible : $e',
      );
    }
  }

  Future<http.Response> _envoyer(
    String methode,
    Uri uri,
    Map<String, dynamic> donnees,
  ) async {
    try {
      final corps = jsonEncode(donnees);

      switch (methode) {
        case 'POST':
          return await http
              .post(uri, headers: headers, body: corps)
              .timeout(_delai);

        case 'PATCH':
          return await http
              .patch(uri, headers: headers, body: corps)
              .timeout(_delai);

        default:
          throw ErreurProfil(
            'Méthode HTTP non supportée : $methode',
          );
      }
    } on TimeoutException {
      throw const ErreurProfil(
        'Le serveur ne répond pas. Vérifiez que Django est démarré.',
      );
    } on ErreurProfil {
      rethrow;
    } catch (e) {
      throw ErreurProfil(
        'Connexion au serveur impossible : $e',
      );
    }
  }

  // ==========================================
  // LECTURE DES RÉPONSES
  // ==========================================

  Map<String, dynamic> _lireJson(http.Response response) {
    if (response.bodyBytes.isEmpty) {
      return <String, dynamic>{};
    }

    try {
      final decode = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decode is Map<String, dynamic>) {
        return decode;
      }

      return <String, dynamic>{
        'detail': decode.toString(),
      };
    } catch (_) {
      return <String, dynamic>{
        'detail': utf8.decode(response.bodyBytes),
      };
    }
  }

  String _messageErreur(http.Response response) {
    final corps = _lireJson(response);

    return corps['detail']?.toString() ??
        corps.toString();
  }
}