import 'package:flutter/material.dart';

import '../config/tableaux_role.dart';
import '../models/profil.dart';
import '../services/utilisateur_service.dart';
import 'connexion_page.dart';
import 'gestion_utilisateurs_page.dart';
import 'recherche_patient_page.dart';

/// Entrée du menu latéral.
class _EntreeMenu {
  final String code;
  final String nom;
  final IconData icone;

  const _EntreeMenu(this.code, this.nom, this.icone);
}

class TableauBordPage extends StatefulWidget {
  final UtilisateurService service;
  final Profil profil;

  const TableauBordPage({
    super.key,
    required this.service,
    required this.profil,
  });

  @override
  State<TableauBordPage> createState() => _TableauBordPageState();
}

class _TableauBordPageState extends State<TableauBordPage> {
  static const bleu = Color(0xFF123B68);
  static const bleuClair = Color(0xFFE5F1FC);
  static const fond = Color(0xFFF4F8FC);
  static const jaune = Color(0xFFE9B84C);

  int pageActive = 0;

  /// Menu réellement autorisé pour ce compte, tel que décidé par Django.
  late final List<_EntreeMenu> menu;

  @override
  void initState() {
    super.initState();
    menu = _construireMenu();
  }

  List<_EntreeMenu> _construireMenu() {
    final config = configTableau(widget.profil.tableau);

    final entrees = <_EntreeMenu>[
      // Le premier élément est toujours le tableau de bord du rôle.
      _EntreeMenu('tableau', config.libelle, config.icone),
    ];

    for (final code in widget.profil.modules) {
      if (code == 'accueil') continue;

      final module = moduleParCode(code);

      if (module == null) continue;

      entrees.add(
        _EntreeMenu(module.code, module.nom, module.icone),
      );
    }

    return entrees;
  }

  void ouvrirPage(int index) {
    if (index < 0 || index >= menu.length) return;

    setState(() {
      pageActive = index;
    });
  }

  void ouvrirModule(String code) {
    final index = menu.indexWhere((entree) => entree.code == code);

    if (index == -1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Ce module n'est pas autorisé pour votre rôle.",
          ),
        ),
      );

      return;
    }

    ouvrirPage(index);
  }

  Future<void> deconnecter() async {
    widget.service.oublierProfil();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const ConnexionPage(),
      ),
      (route) => false,
    );
  }

  String get titrePage {
    if (menu.isEmpty) return widget.profil.tableauTitre;

    return menu[pageActive].nom;
  }

  // ==========================================
  // MENU LATÉRAL
  // ==========================================

  Widget construireMenu({bool mobile = false}) {
    return Container(
      width: mobile ? null : 240,
      color: bleu,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),

            const Icon(
              Icons.health_and_safety,
              size: 48,
              color: Colors.white,
            ),

            const SizedBox(height: 5),

            const Text(
              'SiraSanté',
              style: TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),

            const Text(
              'CSCOM Benkadi',
              style: TextStyle(color: Colors.white70),
            ),

            const SizedBox(height: 20),

            _construireCarteUtilisateur(),

            const SizedBox(height: 16),

            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: menu.length,
                itemBuilder: (context, index) {
                  final entree = menu[index];
                  final actif = pageActive == index;

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        selected: actif,
                        selectedTileColor: jaune,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        leading: Icon(
                          entree.icone,
                          color: actif ? bleu : Colors.white,
                        ),
                        title: Text(
                          entree.nom,
                          style: TextStyle(
                            color: actif ? bleu : Colors.white,
                            fontWeight: actif
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        onTap: () {
                          if (mobile) {
                            Navigator.pop(context);
                          }

                          ouvrirPage(index);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),

            const Divider(
              color: Colors.white24,
              height: 1,
            ),

            Material(
              type: MaterialType.transparency,
              child: ListTile(
                leading: const Icon(
                  Icons.logout,
                  color: Colors.white,
                ),
                title: const Text(
                  'Déconnexion',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: deconnecter,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construireCarteUtilisateur() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.white,
            child: Text(
              _initiale(widget.profil),
              style: const TextStyle(
                color: bleu,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.profil.nomComplet,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text(
                  widget.profil.role,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),

                const Text(
                  '● En ligne',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initiale(Profil profil) {
    final base = profil.prenom.isNotEmpty
        ? profil.prenom
        : (profil.nom.isNotEmpty ? profil.nom : profil.username);

    return base.isEmpty ? '?' : base[0].toUpperCase();
  }

  // ==========================================
  // TABLEAU DE BORD DU RÔLE
  // ==========================================

  Widget construireIndicateur(IndicateurRole indicateur) {
    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              indicateur.icone,
              color: indicateur.couleur,
              size: 30,
            ),

            const SizedBox(height: 12),

            Text(
              indicateur.titre,
              style: const TextStyle(fontSize: 14),
            ),

            const SizedBox(height: 5),

            Text(
              indicateur.valeur,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.bold,
                color: bleu,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget construireAccesRapide(AccesRapideRole acces) {
    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: InkWell(
        onTap: () {
          if (acces.module == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Cette fonctionnalité sera développée prochainement.',
                ),
              ),
            );

            return;
          }

          ouvrirModule(acces.module!);
        },
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 18,
            horizontal: 12,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                acces.icone,
                size: 34,
                color: acces.couleur,
              ),

              const SizedBox(height: 10),

              Text(
                acces.titre,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget construireContenu() {
    final config = configTableau(widget.profil.tableau);

    return LayoutBuilder(
      builder: (context, contraintes) {
        final largeur = contraintes.maxWidth;

        final nombreColonnes = largeur > 1100
            ? 4
            : largeur > 650
                ? 2
                : 1;

        final accesAutorises = config.acces
            .where(
              (acces) =>
                  acces.module == null ||
                  widget.profil.aModule(acces.module!),
            )
            .toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _construireBandeauAccueil(config),

              const SizedBox(height: 20),

              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate:
                    SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: nombreColonnes,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 176,
                ),
                children: config.indicateurs
                    .map(construireIndicateur)
                    .toList(),
              ),

              const SizedBox(height: 25),

              const Text(
                'Accès rapides',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              if (accesAutorises.isEmpty)
                const Text(
                  'Aucun raccourci disponible pour votre rôle.',
                  style: TextStyle(color: Colors.grey),
                )
              else
                GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: largeur > 900 ? 3 : 1,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 108,
                  ),
                  children: accesAutorises
                      .map(construireAccesRapide)
                      .toList(),
                ),

              const SizedBox(height: 25),

              const Text(
                'Derniers patients',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(
                    color: Colors.grey.shade300,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 38,
                      color: Colors.grey,
                    ),

                    SizedBox(height: 8),

                    Text(
                      'Aucun patient enregistré pour le moment.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _construireBandeauAccueil(TableauRoleConfig config) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bleuClair,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bonjour, ${widget.profil.nomComplet} !',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: bleu,
            ),
          ),

          const SizedBox(height: 5),

          Text(config.sousTitre),

          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _construireEtiquette(
                icone: Icons.badge_outlined,
                texte: widget.profil.role,
                couleur: bleu,
              ),
              _construireEtiquette(
                icone: config.icone,
                texte: widget.profil.tableauTitre,
                couleur: const Color(0xFF5284AD),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construireEtiquette({
    required IconData icone,
    required String texte,
    required Color couleur,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: couleur.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 15, color: couleur),
          const SizedBox(width: 6),
          Text(
            texte,
            style: TextStyle(
              color: couleur,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PAGES DES MODULES
  // ==========================================

  Widget construirePageIndisponible(String titre, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.construction,
              size: 55,
              color: Colors.grey,
            ),

            const SizedBox(height: 15),

            Text(
              titre,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: bleu,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget construireAccesRefuse(String module) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.lock_outline,
              size: 55,
              color: Colors.grey,
            ),

            const SizedBox(height: 15),

            const Text(
              'Accès refusé',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: bleu,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Le module « $module » est réservé à un autre rôle. '
              'Le serveur refusera également toute requête directe.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget pagePour(String code) {
    switch (code) {
      case 'tableau':
        return construireContenu();

      case 'patients':
        return RecherchePatientPage(
          service: widget.service,
          peutEnregistrer: widget.profil.peutEnregistrerPatient,
        );

      case 'utilisateurs':
        // Double vérification : le menu n'affiche déjà pas ce module
        // aux non-administrateurs.
        if (!widget.profil.aModule('utilisateurs')) {
          return construireAccesRefuse('Utilisateurs');
        }

        return GestionUtilisateursPage(
          service: widget.service,
          integre: true,
        );

      default:
        final module = moduleParCode(code);

        return construirePageIndisponible(
          module?.nom ?? code,
          descriptionModule(code),
        );
    }
  }

  List<Widget> construirePages() {
    return menu.map((entree) => pagePour(entree.code)).toList();
  }

  // ==========================================
  // STRUCTURE GÉNÉRALE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, contraintes) {
        final mobile = contraintes.maxWidth < 650;

        return Scaffold(
          backgroundColor: fond,

          drawer: mobile
              ? Drawer(
                  width: 280,
                  child: construireMenu(mobile: true),
                )
              : null,

          body: Row(
            children: [
              if (!mobile) construireMenu(),

              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 70,
                      color: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      child: Row(
                        children: [
                          if (mobile)
                            Builder(
                              builder: (context) => IconButton(
                                icon: const Icon(Icons.menu),
                                onPressed: () {
                                  Scaffold.of(context).openDrawer();
                                },
                              ),
                            ),

                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'SiraSanté - CSCOM Benkadi',
                                ),

                                Text(
                                  titrePage,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          if (!mobile)
                            Padding(
                              padding: const EdgeInsets.only(
                                right: 8,
                              ),
                              child: _construireEtiquette(
                                icone: Icons.badge_outlined,
                                texte: widget.profil.role,
                                couleur: bleu,
                              ),
                            ),

                          IconButton(
                            onPressed: () {},
                            icon: const Icon(
                              Icons.notifications_none,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: IndexedStack(
                        index: pageActive,
                        children: construirePages(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
