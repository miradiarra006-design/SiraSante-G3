import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/utilisateur_service.dart';
import '../widgets/app_shell.dart';
import 'connexion_page.dart';

class GestionUtilisateursPage extends StatefulWidget {
  final UtilisateurService service;
  final String username;
  final String role;

  const GestionUtilisateursPage({
    super.key,
    required this.service,
    this.username = 'Administrateur',
    this.role = 'Administrateur',
  });

  @override
  State<GestionUtilisateursPage> createState() =>
      _GestionUtilisateursPageState();
}

class _GestionUtilisateursPageState extends State<GestionUtilisateursPage> {
  static const List<String> roles = <String>[
    'Administrateur',
    'Médecin',
    'Sage-femme',
    'Infirmier',
    "Agent d'accueil",
    'Caissier',
    'Pharmacien',
    'Responsable',
    'Agent suivi CPN',
  ];

  static const List<AppMenuItem> _menuAdmin = <AppMenuItem>[
    AppMenuItem('Tableau de bord', Icons.dashboard_rounded),
    AppMenuItem('Utilisateurs', Icons.manage_accounts_rounded),
    AppMenuItem('Rapports', Icons.assignment_rounded),
    AppMenuItem('Paramètres', Icons.settings_rounded),
  ];

  static const List<String> _breadcrumbs = <String>[
    'Tableau de bord',
    'Gestion des utilisateurs',
    'Rapports',
    'Paramètres',
  ];

  final TextEditingController _rechercheController = TextEditingController();

  List<Map<String, dynamic>> _utilisateurs = <Map<String, dynamic>>[];
  bool _chargement = true;
  String? _erreur;
  String _recherche = '';
  int _pageActive = 1;

  @override
  void initState() {
    super.initState();
    _chargerUtilisateurs(premier: true);
  }

  @override
  void dispose() {
    _rechercheController.dispose();
    super.dispose();
  }

  Future<void> _chargerUtilisateurs({bool premier = false}) async {
    if (!premier) {
      setState(() {
        _chargement = true;
        _erreur = null;
      });
    }

    try {
      final resultat = await widget.service.obtenirUtilisateurs();
      if (!mounted) return;

      setState(() {
        _utilisateurs = resultat
            .map((u) => Map<String, dynamic>.from(u as Map))
            .toList();
        _chargement = false;
        _erreur = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _chargement = false;
        _erreur =
            'Impossible de charger les utilisateurs. Vérifiez la connexion puis réessayez.';
      });
    }
  }

  List<Map<String, dynamic>> get _utilisateursFiltres {
    final requete = _recherche.trim().toLowerCase();
    if (requete.isEmpty) return _utilisateurs;

    return _utilisateurs.where((u) {
      final texte = <Object?>[
        u['first_name'],
        u['last_name'],
        u['username'],
        u['role'],
        u['telephone'],
      ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');
      return texte.contains(requete);
    }).toList();
  }

  int get _nombreActifs =>
      _utilisateurs.where((u) => u['is_active'] == true).length;

  String _nomComplet(Map<String, dynamic> u) {
    final complet =
        '${u['first_name'] ?? ''} ${u['last_name'] ?? ''}'.trim();
    if (complet.isNotEmpty) return complet;
    final identifiant = (u['username'] ?? '').toString().trim();
    return identifiant.isEmpty ? 'Utilisateur' : identifiant;
  }

  String _initiale(Map<String, dynamic> u) {
    final nom = _nomComplet(u);
    return nom.isEmpty ? 'U' : nom.substring(0, 1).toUpperCase();
  }

  void _afficherMessage(String message, {bool succes = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              succes ? AppColors.bleu : const Color(0xFFC0392B),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _ouvrirFormulaire({Map<String, dynamic>? utilisateur}) async {
    final resultat = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FormulaireUtilisateurDialog(
        service: widget.service,
        roles: roles,
        utilisateur: utilisateur,
      ),
    );

    if (resultat == null || !mounted) return;

    await _chargerUtilisateurs();

    _afficherMessage(
      resultat == 'cree'
          ? 'Utilisateur créé avec succès.'
          : 'Utilisateur modifié avec succès.',
    );
  }

  Future<void> _changerEtat(Map<String, dynamic> utilisateur) async {
    final estActif = utilisateur['is_active'] == true;
    final nouvelEtat = !estActif;

    if (estActif) {
      final confirme = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Désactiver ce compte ?'),
          content: Text(
            '${_nomComplet(utilisateur)} ne pourra plus se connecter '
            'tant que le compte restera désactivé.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFC0392B),
                foregroundColor: Colors.white,
              ),
              child: const Text('Désactiver'),
            ),
          ],
        ),
      );

      if (confirme != true || !mounted) return;
    }

    try {
      await widget.service.modifierUtilisateur(
        utilisateur['id'],
        {'is_active': nouvelEtat},
      );

      if (!mounted) return;
      await _chargerUtilisateurs();
      _afficherMessage(nouvelEtat ? 'Compte activé.' : 'Compte désactivé.');
    } catch (e) {
      _afficherMessage('Erreur : $e', succes: false);
    }
  }

  Future<void> _seDeconnecter() async {
    final confirme = await confirmerDeconnexion(context);
    if (!confirme || !mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ConnexionPage()),
      (route) => false,
    );
  }

  void _ouvrirPage(int index) {
    if (index < 0 || index >= _breadcrumbs.length) return;
    if (index == 0) {
      Navigator.of(context).pop();
      return;
    }
    if (index == _pageActive) return;
    setState(() => _pageActive = index);
  }

  Widget _carteStatistique({
    required IconData icone,
    required String valeur,
    required String libelle,
    required Color couleur,
  }) {
    return Container(
      width: 210,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordure),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: couleur.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icone, color: couleur, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  valeur,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.texte,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  libelle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.texteSecondaire,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _badgeRole(String role) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.bleuClair,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.badge_outlined,
            size: 13,
            color: AppColors.bleu,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              role,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.bleu,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badgeStatut(bool actif) {
    final couleur = actif
        ? const Color(0xFF2E9E5B)
        : AppColors.texteSecondaire;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            actif ? 'Actif' : 'Inactif',
            style: TextStyle(
              color: couleur,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(Map<String, dynamic> u) {
    return CircleAvatar(
      radius: 19,
      backgroundColor: AppColors.bleuClair,
      child: Text(
        _initiale(u),
        style: const TextStyle(
          color: AppColors.bleu,
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _enteteTableau() {
    Widget cell(String texte, int flex) => Expanded(
          flex: flex,
          child: Text(
            texte,
            style: const TextStyle(
              color: AppColors.bleu,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      color: const Color(0xFFF3F6FA),
      child: Row(
        children: [
          cell('Utilisateur', 3),
          cell('Identifiant', 2),
          cell('Rôle', 2),
          cell('Téléphone', 2),
          cell('Statut', 2),
          const SizedBox(width: 84, child: Text('Actions')),
        ],
      ),
    );
  }

  Widget _ligneTableau(Map<String, dynamic> u) {
    final actif = u['is_active'] == true;
    final role = (u['role'] ?? '').toString().trim();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.bordure)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                _avatar(u),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _nomComplet(u),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: AppColors.texte,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              (u['username'] ?? '—').toString(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.texte,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _badgeRole(role.isEmpty ? 'Sans rôle' : role),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              (u['telephone'] ?? '—').toString(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.texte,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _badgeStatut(actif),
            ),
          ),
          SizedBox(
            width: 84,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Modifier',
                  onPressed: () => _ouvrirFormulaire(utilisateur: u),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: AppColors.bleu,
                  ),
                ),
                IconButton(
                  tooltip: actif ? 'Désactiver' : 'Activer',
                  onPressed: () => _changerEtat(u),
                  icon: Icon(
                    actif ? Icons.block : Icons.check_circle_outline,
                    size: 20,
                    color: actif
                        ? const Color(0xFFC0392B)
                        : const Color(0xFF2E9E5B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _carteUtilisateur(Map<String, dynamic> u) {
    final actif = u['is_active'] == true;
    final role = (u['role'] ?? '').toString().trim();
    final telephone = (u['telephone'] ?? '').toString().trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bordure),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(u),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nomComplet(u),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppColors.texte,
                      ),
                    ),
                    Text(
                      (u['username'] ?? '—').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.texteSecondaire,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _badgeStatut(actif),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _badgeRole(role.isEmpty ? 'Sans rôle' : role),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FA),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.phone_outlined,
                      size: 13,
                      color: AppColors.texteSecondaire,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      telephone.isEmpty ? '—' : telephone,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.texte,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _ouvrirFormulaire(utilisateur: u),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Modifier'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.bleu,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _changerEtat(u),
                  icon: Icon(
                    actif ? Icons.block : Icons.check_circle_outline,
                    size: 18,
                  ),
                  label: Text(actif ? 'Désactiver' : 'Activer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: actif
                        ? const Color(0xFFFDECEA)
                        : const Color(0xFFE6F5EC),
                    foregroundColor: actif
                        ? const Color(0xFFC0392B)
                        : const Color(0xFF2E9E5B),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construireGestion() {
    final liste = _utilisateursFiltres;

    return LayoutBuilder(
      builder: (context, contraintes) {
        final compact = contraintes.maxWidth < 640;
        final tableau = contraintes.maxWidth >= 880;

        return SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Gestion des comptes',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.texte,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Créer, consulter et gérer les comptes du personnel.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppColors.texteSecondaire,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: _chargement ? null : _chargerUtilisateurs,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Actualiser'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.bleu,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  _carteStatistique(
                    icone: Icons.people_alt_rounded,
                    valeur: '${_utilisateurs.length}',
                    libelle: 'Comptes enregistrés',
                    couleur: AppColors.bleuMoyen,
                  ),
                  _carteStatistique(
                    icone: Icons.verified_user_outlined,
                    valeur: '$_nombreActifs',
                    libelle: 'Comptes actifs',
                    couleur: const Color(0xFF2E9E5B),
                  ),
                  _carteStatistique(
                    icone: Icons.person_off_outlined,
                    valeur: '${_utilisateurs.length - _nombreActifs}',
                    libelle: 'Comptes désactivés',
                    couleur: AppColors.jaune,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.bordure),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (compact) ...[
                      _champRecherche(),
                      const SizedBox(height: 10),
                      _boutonAjouter(),
                    ] else
                      Row(
                        children: [
                          Expanded(child: _champRecherche()),
                          const SizedBox(width: 12),
                          _boutonAjouter(),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: tableau ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: tableau
                      ? Border.all(color: AppColors.bordure)
                      : null,
                ),
                clipBehavior: tableau ? Clip.antiAlias : Clip.none,
                child: Column(
                  children: [
                    if (tableau)
                      if (_chargement)
                        const LinearProgressIndicator(
                          minHeight: 3,
                          backgroundColor: AppColors.bleuClair,
                          color: AppColors.bleuMoyen,
                        ),
                    if (_erreur != null)
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 36,
                              color: AppColors.texteSecondaire,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _erreur!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.texteSecondaire,
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _chargerUtilisateurs,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Réessayer'),
                            ),
                          ],
                        ),
                      )
                    else if (_utilisateurs.isEmpty && _chargement)
                      const Padding(
                        padding: EdgeInsets.all(30),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (liste.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(26),
                        child: Column(
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 38,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _recherche.trim().isNotEmpty
                                  ? 'Aucun utilisateur ne correspond à « ${_recherche.trim()} ».'
                                  : 'Aucun utilisateur enregistré pour le moment.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.texteSecondaire,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (tableau)
                      Column(
                        children: [
                          _enteteTableau(),
                          ...liste.map(_ligneTableau),
                        ],
                      )
                    else
                      ...liste.map(_carteUtilisateur),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _champRecherche() {
    return TextField(
      controller: _rechercheController,
      onChanged: (value) => setState(() => _recherche = value),
      decoration: InputDecoration(
        hintText: 'Rechercher un nom, un identifiant ou un rôle',
        hintStyle: const TextStyle(
          color: AppColors.texteSecondaire,
          fontSize: 14,
        ),
        prefixIcon: const Icon(
          Icons.search,
          color: AppColors.bleu,
          size: 21,
        ),
        suffixIcon: _recherche.isEmpty
            ? null
            : IconButton(
                tooltip: 'Effacer',
                onPressed: () {
                  _rechercheController.clear();
                  setState(() => _recherche = '');
                },
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.texteSecondaire,
                ),
              ),
        filled: true,
        fillColor: const Color(0xFFF7FAFD),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.bordure),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.bordure),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AppColors.bleuMoyen,
            width: 1.6,
          ),
        ),
      ),
    );
  }

  Widget _boutonAjouter() {
    return ElevatedButton.icon(
      onPressed: () => _ouvrirFormulaire(),
      icon: const Icon(Icons.person_add_alt_1, size: 20),
      label: const Text(
        'Ajouter un utilisateur',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.bleu,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Widget _construirePageAttente(String titre, String description) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.construction_rounded,
              size: 46,
              color: AppColors.bleuMoyen,
            ),
            const SizedBox(height: 12),
            Text(
              titre,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.texte,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.texteSecondaire),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      username: widget.username,
      role: widget.role,
      activeIndex: _pageActive,
      breadcrumb: _breadcrumbs[_pageActive],
      items: _menuAdmin,
      onMenuSelected: _ouvrirPage,
      onDeconnexion: _seDeconnecter,
      child: IndexedStack(
        index: _pageActive - 1,
        children: [
          _construireGestion(),
          _construirePageAttente(
            'Rapports',
            'Le module des rapports sera disponible prochainement.',
          ),
          _construirePageAttente(
            'Paramètres',
            'Le module des paramètres sera disponible prochainement.',
          ),
        ],
      ),
    );
  }
}

class _FormulaireUtilisateurDialog extends StatefulWidget {
  final UtilisateurService service;
  final List<String> roles;
  final Map<String, dynamic>? utilisateur;

  const _FormulaireUtilisateurDialog({
    required this.service,
    required this.roles,
    this.utilisateur,
  });

  @override
  State<_FormulaireUtilisateurDialog> createState() =>
      _FormulaireUtilisateurDialogState();
}

class _FormulaireUtilisateurDialogState
    extends State<_FormulaireUtilisateurDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _usernameController;
  late final TextEditingController _nomController;
  late final TextEditingController _prenomController;
  late final TextEditingController _telephoneController;
  final TextEditingController _passwordController = TextEditingController();

  String? _role;
  bool _actif = true;
  bool _enregistrer = false;
  bool _motDePasseVisible = false;
  String? _erreur;

  bool get _creation => widget.utilisateur == null;

  @override
  void initState() {
    super.initState();
    final u = widget.utilisateur;
    _usernameController = TextEditingController(
      text: (u?['username'] ?? '').toString(),
    );
    _nomController = TextEditingController(
      text: (u?['last_name'] ?? '').toString(),
    );
    _prenomController = TextEditingController(
      text: (u?['first_name'] ?? '').toString(),
    );
    _telephoneController = TextEditingController(
      text: (u?['telephone'] ?? '').toString(),
    );

    final roleExistant = (u?['role'] ?? '').toString();
    _role = widget.roles.contains(roleExistant) ? roleExistant : null;
    _actif = u == null ? true : u['is_active'] == true;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _nomController.dispose();
    _prenomController.dispose();
    _telephoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _soumettre() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (_role == null) {
      setState(() => _erreur = 'Veuillez choisir un rôle.');
      return;
    }

    setState(() {
      _enregistrer = true;
      _erreur = null;
    });

    final donnees = <String, dynamic>{
      'username': _usernameController.text.trim(),
      'last_name': _nomController.text.trim(),
      'first_name': _prenomController.text.trim(),
      'telephone': _telephoneController.text.trim(),
      'role': _role,
    };

    try {
      if (_creation) {
        donnees['password'] = _passwordController.text;
        await widget.service.creerUtilisateur(donnees);
      } else {
        donnees['is_active'] = _actif;
        await widget.service.modifierUtilisateur(
          widget.utilisateur!['id'],
          donnees,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(_creation ? 'cree' : 'modifie');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enregistrer = false;
        _erreur = 'Erreur : $e';
      });
    }
  }

  InputDecoration _decoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: AppColors.texteSecondaire,
        fontSize: 14,
      ),
      filled: true,
      fillColor: const Color(0xFFF7FAFD),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.bordure),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.bordure),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: AppColors.bleuMoyen,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFD9534F)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: Color(0xFFD9534F),
          width: 1.6,
        ),
      ),
    );
  }

  Widget _champAvecLabel({
    required String label,
    required Widget enfant,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: AppColors.texte,
          ),
        ),
        const SizedBox(height: 6),
        enfant,
      ],
    );
  }

  Widget _champ({
    required TextEditingController controller,
    required String hint,
    TextInputType clavier = TextInputType.text,
    List<TextInputFormatter>? formateurs,
    String? Function(String?)? validator,
    Widget? suffixIcon,
    bool obscure = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: clavier,
      inputFormatters: formateurs,
      validator: validator,
      obscureText: obscure,
      style: const TextStyle(color: AppColors.texte, fontSize: 14.5),
      decoration: _decoration(hint: hint).copyWith(suffixIcon: suffixIcon),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_enregistrer,
      child: Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.bleuClair,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _creation
                              ? Icons.person_add_alt_1
                              : Icons.edit_outlined,
                          color: AppColors.bleu,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _creation
                              ? 'Créer un utilisateur'
                              : 'Modifier un utilisateur',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.texte,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Fermer',
                        onPressed: _enregistrer
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.texteSecondaire,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, contraintes) {
                      final deuxColonnes = contraintes.maxWidth >= 420;
                      final largeur = deuxColonnes
                          ? (contraintes.maxWidth - 12) / 2
                          : contraintes.maxWidth;

                      return Wrap(
                        spacing: 12,
                        runSpacing: 14,
                        children: [
                          SizedBox(
                            width: largeur,
                            child: _champAvecLabel(
                              label: 'Identifiant *',
                              enfant: _champ(
                                controller: _usernameController,
                                hint: "Nom d'utilisateur",
                                validator: (v) =>
                                    v == null || v.trim().isEmpty
                                        ? 'Identifiant obligatoire.'
                                        : null,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: largeur,
                            child: _champAvecLabel(
                              label: 'Téléphone',
                              enfant: _champ(
                                controller: _telephoneController,
                                hint: '8 chiffres',
                                clavier: TextInputType.phone,
                                formateurs: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(8),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(
                            width: largeur,
                            child: _champAvecLabel(
                              label: 'Nom',
                              enfant: _champ(
                                controller: _nomController,
                                hint: 'Nom',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: largeur,
                            child: _champAvecLabel(
                              label: 'Prénom',
                              enfant: _champ(
                                controller: _prenomController,
                                hint: 'Prénom',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: contraintes.maxWidth,
                            child: _champAvecLabel(
                              label: 'Rôle *',
                              enfant: DropdownButtonFormField<String>(
                                key: const ValueKey('role-formulaire'),
                                initialValue: _role,
                                isExpanded: true,
                                style: const TextStyle(
                                  color: AppColors.texte,
                                  fontSize: 14.5,
                                ),
                                hint: const Text(
                                  'Sélectionner un rôle',
                                  style: TextStyle(
                                    color: AppColors.texteSecondaire,
                                    fontSize: 14,
                                  ),
                                ),
                                decoration: _decoration(),
                                items: widget.roles
                                    .map(
                                      (r) => DropdownMenuItem<String>(
                                        value: r,
                                        child: Text(r),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _enregistrer
                                    ? null
                                    : (value) => setState(() {
                                          _role = value;
                                          _erreur = null;
                                        }),
                                validator: (value) => value == null
                                    ? 'Choisissez un rôle.'
                                    : null,
                              ),
                            ),
                          ),
                          if (_creation)
                            SizedBox(
                              width: contraintes.maxWidth,
                              child: _champAvecLabel(
                                label: 'Mot de passe *',
                                enfant: _champ(
                                  controller: _passwordController,
                                  hint: 'Mot de passe',
                                  obscure: !_motDePasseVisible,
                                  suffixIcon: IconButton(
                                    tooltip: _motDePasseVisible
                                        ? 'Masquer'
                                        : 'Afficher',
                                    onPressed: () => setState(() {
                                      _motDePasseVisible =
                                          !_motDePasseVisible;
                                    }),
                                    icon: Icon(
                                      _motDePasseVisible
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 20,
                                      color: AppColors.texteSecondaire,
                                    ),
                                  ),
                                  validator: (v) => v == null || v.isEmpty
                                      ? 'Mot de passe obligatoire.'
                                      : null,
                                ),
                              ),
                            )
                          else
                            SizedBox(
                              width: contraintes.maxWidth,
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Compte actif',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: AppColors.texte,
                                  ),
                                ),
                                subtitle: Text(
                                  _actif
                                      ? 'L’utilisateur peut se connecter.'
                                      : 'La connexion est bloquée.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.texteSecondaire,
                                  ),
                                ),
                                value: _actif,
                                onChanged: _enregistrer
                                    ? null
                                    : (value) =>
                                        setState(() => _actif = value),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  if (_erreur != null)
                    Container(
                      margin: const EdgeInsets.only(top: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDECEA),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFF5C2C0),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 20,
                            color: Color(0xFFC0392B),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _erreur!,
                              style: const TextStyle(
                                color: Color(0xFF8E2A22),
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _enregistrer
                              ? null
                              : () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            foregroundColor: AppColors.texte,
                            side: const BorderSide(
                              color: Color(0xFFCBD5E1),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Annuler'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _enregistrer ? null : _soumettre,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            backgroundColor: AppColors.bleu,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: _enregistrer
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _creation ? 'Créer le compte' : 'Enregistrer',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
