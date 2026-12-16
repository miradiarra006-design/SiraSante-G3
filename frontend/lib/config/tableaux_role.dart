import 'package:flutter/material.dart';

/// Catalogue visuel des modules de l'application.
///
/// Les codes doivent rester identiques à ceux du backend
/// (`backend/utilisateurs/roles.py`). Le backend reste seul juge des
/// autorisations : un module absent du profil n'est jamais affiché.
class ModuleApp {
  final String code;
  final String nom;
  final IconData icone;

  const ModuleApp({
    required this.code,
    required this.nom,
    required this.icone,
  });
}

const List<ModuleApp> catalogueModules = [
  ModuleApp(
    code: 'accueil',
    nom: 'Accueil',
    icone: Icons.home_rounded,
  ),
  ModuleApp(
    code: 'patients',
    nom: 'Patients',
    icone: Icons.people_alt_rounded,
  ),
  ModuleApp(
    code: 'consultations',
    nom: 'Consultations',
    icone: Icons.medical_services,
  ),
  ModuleApp(
    code: 'medical',
    nom: 'Médical',
    icone: Icons.monitor_heart,
  ),
  ModuleApp(
    code: 'cpn',
    nom: 'Suivi CPN',
    icone: Icons.pregnant_woman,
  ),
  ModuleApp(
    code: 'caisse',
    nom: 'Caisse',
    icone: Icons.point_of_sale,
  ),
  ModuleApp(
    code: 'pharmacie',
    nom: 'Pharmacie',
    icone: Icons.medication,
  ),
  ModuleApp(
    code: 'rapports',
    nom: 'Rapports',
    icone: Icons.bar_chart,
  ),
  ModuleApp(
    code: 'utilisateurs',
    nom: 'Utilisateurs',
    icone: Icons.manage_accounts,
  ),
  ModuleApp(
    code: 'parametres',
    nom: 'Paramètres',
    icone: Icons.settings,
  ),
];

ModuleApp? moduleParCode(String code) {
  for (final module in catalogueModules) {
    if (module.code == code) return module;
  }

  return null;
}

/// Indicateur affiché sur le tableau de bord d'un rôle.
class IndicateurRole {
  final String titre;
  final String valeur;
  final IconData icone;
  final Color couleur;

  const IndicateurRole({
    required this.titre,
    required this.icone,
    required this.couleur,
    this.valeur = '—',
  });
}

/// Raccourci du tableau de bord.
///
/// [module] vaut null quand la fonctionnalité n'est pas encore livrée :
/// un message l'indique alors à l'utilisateur.
class AccesRapideRole {
  final String titre;
  final IconData icone;
  final Color couleur;
  final String? module;

  const AccesRapideRole({
    required this.titre,
    required this.icone,
    required this.couleur,
    this.module,
  });
}

/// Description complète du tableau de bord d'un rôle.
class TableauRoleConfig {
  final String libelle;
  final IconData icone;
  final String sousTitre;
  final List<IndicateurRole> indicateurs;
  final List<AccesRapideRole> acces;

  const TableauRoleConfig({
    required this.libelle,
    required this.icone,
    required this.sousTitre,
    required this.indicateurs,
    required this.acces,
  });
}

const Color bleu = Color(0xFF123B68);
const Color bleuMoyen = Color(0xFF5284AD);
const Color jaune = Color(0xFFE9B84C);
const Color vert = Color(0xFF0E7C58);

const Map<String, TableauRoleConfig> tableauxParRole = {
  'administration': TableauRoleConfig(
    libelle: 'Administration',
    icone: Icons.admin_panel_settings,
    sousTitre:
        'Gestion des comptes, des rôles et supervision du système.',
    indicateurs: [
      IndicateurRole(
        titre: 'Comptes utilisateurs',
        icone: Icons.manage_accounts,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Rôles configurés',
        icone: Icons.badge_outlined,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Patients enregistrés',
        icone: Icons.people,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Actions auditées',
        icone: Icons.history,
        couleur: jaune,
      ),
    ],
    acces: [
      AccesRapideRole(
        titre: 'Gérer les utilisateurs',
        icone: Icons.manage_accounts,
        couleur: bleuMoyen,
        module: 'utilisateurs',
      ),
      AccesRapideRole(
        titre: 'Rechercher un patient',
        icone: Icons.search,
        couleur: bleuMoyen,
        module: 'patients',
      ),
      AccesRapideRole(
        titre: 'Rapports',
        icone: Icons.bar_chart,
        couleur: vert,
        module: 'rapports',
      ),
    ],
  ),
  'accueil': TableauRoleConfig(
    libelle: 'Accueil',
    icone: Icons.support_agent,
    sousTitre:
        "Accueil des patients, recherche et enregistrement des dossiers.",
    indicateurs: [
      IndicateurRole(
        titre: 'Patients enregistrés',
        icone: Icons.people,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Tickets en attente',
        icone: Icons.confirmation_number,
        couleur: jaune,
      ),
      IndicateurRole(
        titre: 'Consultations du jour',
        icone: Icons.medical_services,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Paiements (espèces)',
        icone: Icons.payments,
        couleur: jaune,
      ),
    ],
    acces: [
      AccesRapideRole(
        titre: 'Rechercher un patient',
        icone: Icons.search,
        couleur: bleuMoyen,
        module: 'patients',
      ),
      AccesRapideRole(
        titre: 'Enregistrer un patient',
        icone: Icons.person_add_alt_1,
        couleur: vert,
      ),
    ],
  ),
  'caisse': TableauRoleConfig(
    libelle: 'Caisse',
    icone: Icons.point_of_sale,
    sousTitre:
        'Encaissement des prestations et suivi des paiements.',
    indicateurs: [
      IndicateurRole(
        titre: 'Encaissements du jour',
        icone: Icons.payments,
        couleur: jaune,
      ),
      IndicateurRole(
        titre: 'Tickets à payer',
        icone: Icons.confirmation_number,
        couleur: jaune,
      ),
      IndicateurRole(
        titre: 'Recus emis',
        icone: Icons.receipt_long,
        couleur: bleuMoyen,
      ),
    ],
    acces: [
      AccesRapideRole(
        titre: 'Ouvrir la caisse',
        icone: Icons.point_of_sale,
        couleur: jaune,
        module: 'caisse',
      ),
      AccesRapideRole(
        titre: 'Rechercher un patient',
        icone: Icons.search,
        couleur: bleuMoyen,
        module: 'patients',
      ),
    ],
  ),
  'medical': TableauRoleConfig(
    libelle: 'Médical',
    icone: Icons.monitor_heart,
    sousTitre:
        'Consultations, dossiers médicaux et prescriptions.',
    indicateurs: [
      IndicateurRole(
        titre: 'Patients du jour',
        icone: Icons.people,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Consultations à faire',
        icone: Icons.medical_services,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Prescriptions émises',
        icone: Icons.receipt_long,
        couleur: jaune,
      ),
    ],
    acces: [
      AccesRapideRole(
        titre: 'Rechercher un patient',
        icone: Icons.search,
        couleur: bleuMoyen,
        module: 'patients',
      ),
      AccesRapideRole(
        titre: 'Nouvelle consultation',
        icone: Icons.medical_services,
        couleur: bleuMoyen,
        module: 'consultations',
      ),
    ],
  ),
  'pharmacie': TableauRoleConfig(
    libelle: 'Pharmacie',
    icone: Icons.medication,
    sousTitre:
        'Délivrance des prescriptions et suivi du stock.',
    indicateurs: [
      IndicateurRole(
        titre: 'Prescriptions à servir',
        icone: Icons.receipt_long,
        couleur: jaune,
      ),
      IndicateurRole(
        titre: 'Produits en stock faible',
        icone: Icons.inventory_2,
        couleur: jaune,
      ),
      IndicateurRole(
        titre: 'Délivrances du jour',
        icone: Icons.medication,
        couleur: bleuMoyen,
      ),
    ],
    acces: [
      AccesRapideRole(
        titre: 'Ouvrir la pharmacie',
        icone: Icons.medication,
        couleur: jaune,
        module: 'pharmacie',
      ),
      AccesRapideRole(
        titre: 'Rechercher un patient',
        icone: Icons.search,
        couleur: bleuMoyen,
        module: 'patients',
      ),
    ],
  ),
  'cpn': TableauRoleConfig(
    libelle: 'Suivi CPN',
    icone: Icons.pregnant_woman,
    sousTitre:
        'Consultations prénatales et suivi des grossesses.',
    indicateurs: [
      IndicateurRole(
        titre: 'CPN du jour',
        icone: Icons.pregnant_woman,
        couleur: jaune,
      ),
      IndicateurRole(
        titre: 'Grossesses suivies',
        icone: Icons.favorite,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Rendez-vous à venir',
        icone: Icons.event,
        couleur: bleuMoyen,
      ),
    ],
    acces: [
      AccesRapideRole(
        titre: 'Ouvrir le suivi CPN',
        icone: Icons.pregnant_woman,
        couleur: jaune,
        module: 'cpn',
      ),
      AccesRapideRole(
        titre: 'Rechercher un patient',
        icone: Icons.search,
        couleur: bleuMoyen,
        module: 'patients',
      ),
    ],
  ),
  'supervision': TableauRoleConfig(
    libelle: 'Supervision',
    icone: Icons.insights,
    sousTitre:
        'Vue d\'ensemble de l\'activité du centre de santé.',
    indicateurs: [
      IndicateurRole(
        titre: 'Patients enregistrés',
        icone: Icons.people,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Consultations du jour',
        icone: Icons.medical_services,
        couleur: bleuMoyen,
      ),
      IndicateurRole(
        titre: 'Recettes du jour',
        icone: Icons.payments,
        couleur: jaune,
      ),
      IndicateurRole(
        titre: 'Prescriptions servies',
        icone: Icons.medication,
        couleur: jaune,
      ),
    ],
    acces: [
      AccesRapideRole(
        titre: 'Rapports',
        icone: Icons.bar_chart,
        couleur: vert,
        module: 'rapports',
      ),
      AccesRapideRole(
        titre: 'Rechercher un patient',
        icone: Icons.search,
        couleur: bleuMoyen,
        module: 'patients',
      ),
    ],
  ),
};

TableauRoleConfig configTableau(String cle) {
  return tableauxParRole[cle] ?? tableauxParRole['accueil']!;
}

/// Titre de la page « module non encore développé ».
String descriptionModule(String code) {
  switch (code) {
    case 'consultations':
      return 'La gestion des consultations sera disponible prochainement.';
    case 'medical':
      return 'Le dossier médical patient sera disponible avec US02.';
    case 'caisse':
      return 'Le module de caisse sera disponible prochainement.';
    case 'pharmacie':
      return 'Le module pharmacie sera disponible prochainement.';
    case 'cpn':
      return 'Le suivi des consultations prénatales sera disponible prochainement.';
    case 'rapports':
      return 'Les rapports et statistiques seront disponibles prochainement.';
    case 'parametres':
      return 'Les paramètres du système seront disponibles prochainement.';
    default:
      return 'Ce module sera bientôt disponible.';
  }
}
