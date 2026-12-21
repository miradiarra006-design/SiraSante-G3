/// Profil du compte connecté, tel que renvoyé par `GET /api/moi/`.
///
/// Le frontend ne fait qu'afficher ce que le backend autorise : la
/// sécurité réelle est appliquée côté Django à chaque requête.
class Profil {
  final int id;
  final String username;
  final String nom;
  final String prenom;
  final String telephone;

  /// Rôle principal (celui qui décide du tableau de bord).
  final String role;

  /// Tous les rôles du compte, du plus prioritaire au moins prioritaire.
  final List<String> roles;

  /// Clé du tableau de bord : administration, accueil, caisse,
  /// medical, pharmacie, cpn, supervision.
  final String tableau;

  final String tableauTitre;

  /// Modules autorisés, déjà triés par le backend.
  final List<String> modules;

  final bool superutilisateur;

  const Profil({
    required this.id,
    required this.username,
    required this.nom,
    required this.prenom,
    required this.telephone,
    required this.role,
    required this.roles,
    required this.tableau,
    required this.tableauTitre,
    required this.modules,
    required this.superutilisateur,
  });

  String get nomComplet {
    final complet = '$prenom $nom'.trim();

    return complet.isEmpty ? username : complet;
  }

  bool aModule(String module) => modules.contains(module);

  bool aRole(String roleCherche) => roles.contains(roleCherche);

  /// Vrai si le compte peut enregistrer un patient (US04).
  bool get peutEnregistrerPatient =>
      aRole("Agent d'accueil") || aRole('Administrateur');

  /// Vrai si le compte peut créer un ticket (US12).
  bool get peutCreerTicket =>
      aRole("Agent d'accueil") ||
      aRole('Caissier') ||
      aRole('Administrateur');

  /// Vrai si le compte peut vérifier l'assurance d'un patient (US05).
  bool get peutVerifierAssurance =>
      aRole("Agent d'accueil") ||
      aRole('Caissier') ||
      aRole('Administrateur');

  factory Profil.depuisJson(Map<String, dynamic> json) {
    final modules = (json['modules'] as List<dynamic>? ?? [])
        .map((element) => element.toString())
        .toList();

    final roles = (json['roles'] as List<dynamic>? ?? [])
        .map((element) => element.toString())
        .toList();

    return Profil(
      id: json['id'] as int? ?? 0,
      username: json['username']?.toString() ?? '',
      nom: json['nom']?.toString() ?? '',
      prenom: json['prenom']?.toString() ?? '',
      telephone: json['telephone']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      roles: roles,
      tableau: json['tableau']?.toString() ?? 'accueil',
      tableauTitre:
          json['tableau_titre']?.toString() ?? 'Tableau de bord',
      modules: modules,
      superutilisateur: json['superutilisateur'] == true,
    );
  }
}
