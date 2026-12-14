import 'dart:convert';
import 'package:http/http.dart' as http;

class UtilisateurService {
  static const String baseUrl = 'http://127.0.0.1:8000/api';

  String? _authToken;

  void definirAuthentification(String username, String password) {
    _authToken = base64Encode(utf8.encode('$username:$password'));
  }

  Map<String, String> get headers => {
        'Content-Type': 'application/json; charset=utf-8',
        if (_authToken != null)
          'Authorization': 'Basic $_authToken',
      };

  // ==============================
  // UTILISATEURS
  // ==============================

  Future<Map<String, dynamic>> obtenirMonProfil() async {
    final response = await http.get(
      Uri.parse('$baseUrl/utilisateurs/moi/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception(
      'Impossible de récupérer le profil : ${response.body}',
    );
  }

  Future<List<dynamic>> obtenirUtilisateurs() async {
    final response = await http.get(
      Uri.parse('$baseUrl/utilisateurs/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception('Impossible de charger les utilisateurs.');
  }

  Future<void> creerUtilisateur(Map<String, dynamic> donnees) async {
    final response = await http.post(
      Uri.parse('$baseUrl/utilisateurs/'),
      headers: headers,
      body: jsonEncode(donnees),
    );

    if (response.statusCode != 201) {
      throw Exception('Erreur de création : ${response.body}');
    }
  }

  Future<void> modifierUtilisateur(
    int id,
    Map<String, dynamic> donnees,
  ) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/utilisateurs/$id/'),
      headers: headers,
      body: jsonEncode(donnees),
    );

    if (response.statusCode != 200) {
      throw Exception('Erreur de modification : ${response.body}');
    }
  }

  // ==============================
  // PATIENTS — US02
  // ==============================

  Future<List<dynamic>> obtenirPatients() async {
    final response = await http.get(
      Uri.parse('$baseUrl/patients/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception(
      'Impossible de charger les patients : ${response.body}',
    );
  }

  // ==============================
  // ENREGISTREMENT PATIENT — US04
  // ==============================

  Future<Map<String, dynamic>> enregistrerPatient(
    Map<String, dynamic> donnees,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/patients/enregistrer/'),
      headers: headers,
      body: jsonEncode(donnees),
    );

    if (response.statusCode == 201) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception(
      'Erreur lors de l’enregistrement : ${response.body}',
    );
  }

  // ==============================
  // DOSSIER MÉDICAL — US02
  // ==============================

  Future<Map<String, dynamic>> obtenirDossierMedical(int id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/patients/$id/dossier/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception(
      'Impossible de charger le dossier médical : ${response.body}',
    );
  }
}
