import 'package:flutter/material.dart';

import '../services/activite_service.dart';
import '../services/utilisateur_service.dart';
import '../widgets/app_shell.dart';
import 'caisse/caisse_page.dart';
import 'caisse/ticket_dialog.dart';
import 'connexion_page.dart';
import 'consultations/consultations_page.dart';
import 'enregistrement_patient_page.dart';
import 'gestion_utilisateurs_page.dart';
import 'recherche_patient_page.dart';
import 'pharmacie/pharmacie_page.dart';

class TableauBordPage extends StatefulWidget {
  final UtilisateurService service;
  final String username;
  final String role;

  const TableauBordPage({
    super.key,
    required this.service,
    this.username = 'Utilisateur',
    this.role = "Agent d'accueil",
  });

  @override
  State<TableauBordPage> createState() => _TableauBordPageState();
}

class _TableauBordPageState extends State<TableauBordPage> {
  final GlobalKey<RecherchePatientPageState> _rechercheKey =
      GlobalKey<RecherchePatientPageState>();

  int _pageActive = 0;

  List<Map<String, dynamic>> _patients = <Map<String, dynamic>>[];

  bool _chargementPatients = true;
  bool _erreurPatients = false;

  bool get _peutCreerTicket {
    final role = widget.role.trim().toLowerCase();

    return role == "agent d'accueil" ||
        role == 'caissier' ||
        role == 'administrateur';
  }

  bool get _peutVerifierAssurance => _peutCreerTicket;

  bool get _estAdministrateur {
    final role = widget.role.trim().toLowerCase();

    return role == 'administrateur' || role == 'admin';
  }

  bool get _inclureCaisse {
    final role = widget.role.trim().toLowerCase();

    return _estAdministrateur || role == 'caissier';
  }

  bool get _inclurePharmacie {
    return widget.service.profil?.aModule('pharmacie') == true;
  }

  int get _indexUtilisateurs => _inclureCaisse ? 4 : 3;

  List<AppMenuItem> get _menuItems {
    return <AppMenuItem>[
      menuAgent[0],
      menuAgent[1],

      if (_inclureCaisse)
        const AppMenuItem(
          'Caisse',
          Icons.point_of_sale_rounded,
        ),

      menuAgent[2],

      if (_estAdministrateur)
        const AppMenuItem(
          'Utilisateurs',
          Icons.manage_accounts_rounded,
        ),

      if (_inclurePharmacie)
        const AppMenuItem(
          'Pharmacie',
          Icons.medication_rounded,
        ),

      menuAgent[3],
      menuAgent[4],
    ];
  }

  List<String> get _breadcrumbs {
    return <String>[
      'Accueil',
      "Recherche d'un patient",

      if (_inclureCaisse) 'Caisse',

      'Consultations',

      if (_estAdministrateur) 'Gestion des utilisateurs',

      if (_inclurePharmacie) 'Pharmacie',

      'Rapports',
      'Paramètres',
    ];
  }

  @override
  void initState() {
    super.initState();
    _chargerPatients(initial: true);
  }

  Future<void> _chargerPatients({bool initial = false}) async {
    if (!initial) {
      setState(() {
        _chargementPatients = true;
        _erreurPatients = false;
      });
    }

    try {
      final donnees = await widget.service.obtenirPatients();

      if (!mounted) return;

      setState(() {
        _patients = donnees
            .map((patient) => Map<String, dynamic>.from(patient))
            .toList();

        _chargementPatients = false;
        _erreurPatients = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _chargementPatients = false;
        _erreurPatients = true;
      });
    }
  }

  void _ouvrirPage(int index) {
    if (index < 0 || index >= _breadcrumbs.length) return;

    if (_estAdministrateur && index == _indexUtilisateurs) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => GestionUtilisateursPage(
            service: widget.service,
            username: widget.username,
            role: widget.role,
          ),
        ),
      );

      return;
    }

    if (index == _pageActive) return;

    setState(() {
      _pageActive = index;
    });
  }

  Future<void> _creerTicketDepuisAccueil() async {
    if (_chargementPatients) {
      _afficherMessage(
        'La liste des patients est encore en cours de chargement.',
      );
      return;
    }

    if (_erreurPatients) {
      _afficherMessage(
        'Impossible de charger les patients. Réessayez.',
      );
      return;
    }

    if (_patients.isEmpty) {
      _afficherMessage(
        'Enregistrez d’abord un patient pour créer un ticket.',
      );
      return;
    }

    final patient = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choisir un patient'),
        content: SizedBox(
          width: 420,
          height: _patients.length < 6
              ? _patients.length * 72.0
              : 420,
          child: ListView.separated(
            itemCount: _patients.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final patient = _patients[index];

              final nom =
                  '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}'
                      .trim();

              return ListTile(
                key: ValueKey('ticket-patient-${patient['id']}'),
                title: Text(
                  nom.isEmpty ? 'Patient' : nom,
                ),
                subtitle: Text(
                  'Dossier ${patient['numero_dossier'] ?? '—'} · '
                  '${patient['telephone'] ?? '—'}',
                ),
                onTap: () => Navigator.pop(dialogContext, patient),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
        ],
      ),
    );

    if (patient == null || !mounted) return;

    await creerTicketPour(
      context,
      ActiviteService(widget.service),
      patient,
    );
  }

  Future<void> _ouvrirEnregistrementPatient() async {
    final resultat = await Navigator.of(context)
        .push<ResultatEnregistrementPatient>(
      MaterialPageRoute(
        builder: (_) => EnregistrerPatientPage(
          service: widget.service,
          username: widget.username,
          role: widget.role,
        ),
      ),
    );

    if (!mounted || resultat == null) return;

    final pageDemandee = resultat.pageDemandee;

    if (pageDemandee != null &&
        pageDemandee >= 0 &&
        pageDemandee < _breadcrumbs.length) {
      setState(() {
        _pageActive = pageDemandee;
      });
    }

    if (resultat.enregistre) {
      setState(() {
        _pageActive = 1;
      });

      _rechercheKey.currentState?.rafraichir();

      _chargerPatients();
    }
  }

  Future<void> _seDeconnecter() async {
    final confirme = await confirmerDeconnexion(context);

    if (!confirme || !mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const ConnexionPage(),
      ),
      (route) => false,
    );
  }

  void _afficherMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.bleu,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
        border: Border.all(
          color: AppColors.bordure,
        ),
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
            child: Icon(
              icone,
              color: couleur,
              size: 24,
            ),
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

  Widget _construireAccueil() {
    final nomAffiche = widget.username.trim().isEmpty
        ? 'Utilisateur'
        : widget.username.trim();

    final nombrePatients = _chargementPatients || _erreurPatients
        ? '—'
        : '${_patients.length}';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF143F6E),
                  Color(0xFF0B2442),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bienvenue sur SiraSanté',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'CSCOM Benkadi — Gestion des patients et des consultations.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const SiraSanteLogo(size: 48),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _carteStatistique(
                icone: Icons.people_alt_rounded,
                valeur: nombrePatients,
                libelle: 'Patients enregistrés',
                couleur: AppColors.bleuMoyen,
              ),
              _carteStatistique(
                icone: Icons.medical_services,
                valeur: '—',
                libelle: 'Consultations du jour',
                couleur: const Color(0xFF2E9E5B),
              ),
              _carteStatistique(
                icone: Icons.event_available,
                valeur: '—',
                libelle: 'Rendez-vous à venir',
                couleur: AppColors.jaune,
              ),
            ],
          ),

          const SizedBox(height: 24),

          const Text(
            'Actions rapides',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.texte,
            ),
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              ElevatedButton.icon(
                onPressed: () => _ouvrirPage(1),
                icon: const Icon(Icons.search),
                label: const Text('Rechercher un patient'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.bleu,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size(0, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              ElevatedButton.icon(
                onPressed: _ouvrirEnregistrementPatient,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Enregistrer un patient'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.jaune,
                  foregroundColor: AppColors.bleuFonce,
                  elevation: 0,
                  minimumSize: const Size(0, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              if (_peutCreerTicket)
                OutlinedButton.icon(
                  onPressed: _creerTicketDepuisAccueil,
                  icon: const Icon(
                    Icons.confirmation_number_outlined,
                  ),
                  label: const Text('Créer un ticket'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.bleu,
                    side: const BorderSide(
                      color: AppColors.bordure,
                    ),
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 26),

          const Text(
            'Derniers patients enregistrés',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.texte,
            ),
          ),

          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.bordure,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: _chargementPatients
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                : _erreurPatients
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Impossible de charger les patients.',
                                style: TextStyle(
                                  color: AppColors.texteSecondaire,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _chargerPatients,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Réessayer'),
                            ),
                          ],
                        ),
                      )
                    : _patients.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Aucun patient enregistré pour le moment.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.texteSecondaire,
                              ),
                            ),
                          )
                        : Column(
                            children: _patients
                                .take(5)
                                .map(
                                  (patient) => ListTile(
                                    leading: const CircleAvatar(
                                      backgroundColor:
                                          AppColors.bleuClair,
                                      child: Icon(
                                        Icons.person,
                                        color: AppColors.bleu,
                                      ),
                                    ),
                                    title: Text(
                                      '${patient['prenom'] ?? ''} '
                                              '${patient['nom'] ?? ''}'
                                          .trim(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'N° ${patient['numero_dossier'] ?? '—'}'
                                      '  •  ${patient['telephone'] ?? '—'}',
                                    ),
                                    trailing: TextButton(
                                      onPressed: () => _ouvrirPage(1),
                                      child: const Text('Voir'),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
          ),

          const SizedBox(height: 8),

          Text(
            'Connecté en tant que $nomAffiche (${widget.role}).',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.texteSecondaire,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirePageAttente(
    String titre,
    String description,
  ) {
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
              style: const TextStyle(
                color: AppColors.texteSecondaire,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _construireAccueil(),

      RecherchePatientPage(
        key: _rechercheKey,
        service: widget.service,
        peutCreerTicket: _peutCreerTicket,
        peutVerifierAssurance: _peutVerifierAssurance,
        onNouveauPatient: _ouvrirEnregistrementPatient,
      ),

      if (_inclureCaisse)
        CaissePage(service: widget.service),

      ConsultationsPage(service: widget.service),

      if (_estAdministrateur)
        _construirePageAttente(
          'Gestion des utilisateurs',
          'Ouvrez ce module depuis le menu pour gérer les comptes.',
        ),

      if (_inclurePharmacie)
        PharmaciePage(service: widget.service),

      _construirePageAttente(
        'Rapports',
        'Le module des rapports sera disponible prochainement.',
      ),

      _construirePageAttente(
        'Paramètres',
        'Le module des paramètres sera disponible prochainement.',
      ),
    ];

    return AppShell(
      items: _menuItems,
      username: widget.username,
      role: widget.role.isEmpty
          ? "Agent d'accueil"
          : widget.role,
      activeIndex: _pageActive,
      breadcrumb: _breadcrumbs[_pageActive],
      onMenuSelected: _ouvrirPage,
      onDeconnexion: _seDeconnecter,
      child: IndexedStack(
        index: _pageActive,
        children: pages,
      ),
    );
  }
}