import 'dart:convert';

import 'package:http/http.dart' as http;

import 'utilisateur_service.dart';

class PharmacieService {
  final UtilisateurService utilisateurService;

  PharmacieService(this.utilisateurService);

  String get baseUrl => UtilisateurService.baseUrl;

  Map<String, String> get headers => utilisateurService.headers;

  // =========================
  // MÉDICAMENTS
  // =========================

  Future<List<dynamic>> obtenirMedicaments() async {
    final response = await http.get(
      Uri.parse('$baseUrl/pharmacie/medicaments/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception('Impossible de charger les médicaments.');
  }

  Future<void> creerMedicament(Map<String, dynamic> donnees) async {
    final response = await http.post(
      Uri.parse('$baseUrl/pharmacie/medicaments/'),
      headers: headers,
      body: jsonEncode(donnees),
    );

    if (response.statusCode != 201) {
      throw Exception('Erreur de création du médicament : ${response.body}');
    }
  }

  // =========================
  // FOURNISSEURS
  // =========================

  Future<List<dynamic>> obtenirFournisseurs() async {
    final response = await http.get(
      Uri.parse('$baseUrl/pharmacie/fournisseurs/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception('Impossible de charger les fournisseurs.');
  }

  Future<void> creerFournisseur(Map<String, dynamic> donnees) async {
    final response = await http.post(
      Uri.parse('$baseUrl/pharmacie/fournisseurs/'),
      headers: headers,
      body: jsonEncode(donnees),
    );

    if (response.statusCode != 201) {
      throw Exception('Erreur de création du fournisseur : ${response.body}');
    }
  }

  // =========================
  // COMMANDES
  // =========================

  Future<List<dynamic>> obtenirCommandes() async {
    final response = await http.get(
      Uri.parse('$baseUrl/pharmacie/commandes/'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    throw Exception('Impossible de charger les commandes.');
  }

  Future<void> creerCommande(Map<String, dynamic> donnees) async {
    final response = await http.post(
      Uri.parse('$baseUrl/pharmacie/commandes/'),
      headers: headers,
      body: jsonEncode(donnees),
    );

    if (response.statusCode != 201) {
      throw Exception('Erreur de création de la commande : ${response.body}');
    }
  }
}