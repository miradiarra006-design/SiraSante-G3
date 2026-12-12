import 'dart:convert';
import 'package:http/http.dart' as http;

class UtilisateurService {
  static const String baseUrl = 'http://127.0.0.1:8080/api';

  String? _authToken;

  void definirAuthentification(String username, String password) {
    _authToken = base64Encode(utf8.encode('$username:$password'));
  }

  Map<String, String> get headers => {
        'Content-Type': 'application/json; charset=utf-8',
        if (_authToken != null)
          'Authorization': 'Basic $_authToken',
      };

  Future<List<dynamic>> obtenirUtilisateurs() async {
    final response = await http.get(
      Uri.parse('$baseUrl/utilisateurs/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception('Impossible de charger les utilisateurs : ${response.body}');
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
}