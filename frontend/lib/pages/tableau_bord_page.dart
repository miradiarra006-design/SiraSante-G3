import 'package:flutter/material.dart';

import '../services/activite_service.dart';
import '../services/utilisateur_service.dart';
import '../widgets/app_shell.dart';
import 'caisse/caisse_page.dart';
import 'caisse/ticket_dialog.dart';
import 'connexion_page.dart';
import 'enregistrement_patient_page.dart';
import 'gestion_utilisateurs_page.dart';
import 'recherche_patient_page.dart';
import 'rapports_page.dart';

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
    return widget.role.trim().toLowerCase() == "agent d'accueil";
  }

  bool get _peutEnregistrerPatient {
    final role = widget.role.trim().toLowerCase();
    return role == "agent d'accueil" || role == 'administrateur';
  }

  bool get _peutVerifierAssurance {
    final role = widget.role.trim().toLowerCase();
    return role == "agent d'accueil" ||
        role == 'caissier' ||
        role == 'administrateur';
  }

  bool get _estAdministrateur {
    final role = widget.role.trim().toLowerCase();
    return role == 'administrateur' || role == 'admin';
  }

  bool get _inclureCaisse => widget.role.trim().toLowerCase() == 'caissier';

  List<AppMenuItem> get _menuItems => menuPourRole(widget.role);

  List<String> get _breadcrumbs {
    if (_estAdministrateur) {
      return const [
        'Accueil',
        'Gestion des utilisateurs',
        'Rapports',
        'Paramètres',
      ];
    }

    if (_inclureCaisse) {
      return const ['Accueil', 'Patients', 'Caisse', 'Rapports', 'Paramètres'];
    }

    return const ['Accueil', 'Patients'];
  }

  @override
  void initState() {
    super.initState();

    if (!_estAdministrateur) {
      _chargerPatients(initial: true);
    }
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
      _afficherMessage('Impossible de charger les patients. Réessayez.');
      return;
    }

    if (_patients.isEmpty) {
      _afficherMessage('Enregistrez d’abord un patient pour créer un ticket.');
      return;
    }

    final patient = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choisir un patient'),
        content: SizedBox(
          width: 420,
          height: _patients.length < 6 ? _patients.length * 72.0 : 420,
          child: ListView.separated(
            itemCount: _patients.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final patient = _patients[index];
              final nom = '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}'
                  .trim();

              return ListTile(
                key: ValueKey('ticket-patient-${patient['id']}'),
                title: Text(nom.isEmpty ? 'Patient' : nom),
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

    await creerTicketPour(context, ActiviteService(widget.service), patient);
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
      setState(() => _pageActive = pageDemandee);
    }

    if (resultat.enregistre) {
      setState(() => _pageActive = 1);
      _rechercheKey.currentState?.rafraichir();
      _chargerPatients();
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
                colors: [Color(0xFF143F6E), Color(0xFF0B2442)],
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
                        'CSCOM Benkadi — Gestion et suivi des patients.',

                        style: TextStyle(color: Colors.white70, fontSize: 13),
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
              if (_peutEnregistrerPatient)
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
                  icon: const Icon(Icons.confirmation_number_outlined),
                  label: const Text('Créer un ticket'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.bleu,
                    side: const BorderSide(color: AppColors.bordure),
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
              border: Border.all(color: AppColors.bordure),
            ),
            clipBehavior: Clip.antiAlias,
            child: _chargementPatients
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : _erreurPatients
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Impossible de charger les patients.',
                            style: TextStyle(color: AppColors.texteSecondaire),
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
                      style: TextStyle(color: AppColors.texteSecondaire),
                    ),
                  )
                : Column(
                    children: _patients
                        .take(5)
                        .map(
                          (patient) => ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.bleuClair,
                              child: Icon(Icons.person, color: AppColors.bleu),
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

  Widget _construireAccueilAdministrateur() {
    final nom = widget.username.trim().isEmpty
        ? 'Administrateur'
        : widget.username.trim();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF143F6E), Color(0xFF0B2442)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bienvenue dans l’administration',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'CSCOM Benkadi - Administration de SiraSanté.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          Text(
            'Bonjour $nom',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.texte,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Depuis cet espace, vous pouvez administrer '
            'les comptes utilisateurs de la plateforme.',
            style: TextStyle(color: AppColors.texteSecondaire),
          ),

          const SizedBox(height: 24),

          SizedBox(
            width: 300,
            child: Card(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.bordure),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _ouvrirPage(1),
                child: const Padding(
                  padding: EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(
                        Icons.manage_accounts_rounded,
                        size: 38,
                        color: AppColors.bleu,
                      ),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gestion des utilisateurs',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.texte,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'Créer et gérer les comptes.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.texteSecondaire,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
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
    late final List<Widget> pages;

    if (_estAdministrateur) {
      pages = [
        _construireAccueilAdministrateur(),

        GestionUtilisateursPage(
          service: widget.service,
          username: widget.username,
          role: widget.role,
        ),

        RapportsPage(service: widget.service),

        _construirePageAttente(
          'Paramètres',
          'Les paramètres de l’application seront disponibles prochainement.',
        ),
      ];
    } else if (_inclureCaisse) {
      pages = [
        _construireAccueil(),

        RecherchePatientPage(
          key: _rechercheKey,
          service: widget.service,
          peutCreerTicket: _peutCreerTicket,
          peutVerifierAssurance: _peutVerifierAssurance,
          onNouveauPatient: _ouvrirEnregistrementPatient,
          peutEnregistrerPatient: _peutEnregistrerPatient,
        ),

        CaissePage(service: widget.service),

        RapportsPage(service: widget.service),

        _construirePageAttente(
          'Paramètres',
          'Le module des paramètres sera disponible prochainement.',
        ),
      ];
    } else {
      pages = [
        _construireAccueil(),

        RecherchePatientPage(
          key: _rechercheKey,
          service: widget.service,
          peutCreerTicket: _peutCreerTicket,
          peutVerifierAssurance: _peutVerifierAssurance,
          onNouveauPatient: _ouvrirEnregistrementPatient,
          peutEnregistrerPatient: _peutEnregistrerPatient,
        ),

        RapportsPage(service: widget.service),

        _construirePageAttente(
          'Paramètres',
          'Le module des paramètres sera disponible prochainement.',
        ),
      ];
    }

    return AppShell(
      items: _menuItems,
      username: widget.username,
      role: widget.role.isEmpty ? "Agent d'accueil" : widget.role,
      activeIndex: _pageActive,
      breadcrumb: _breadcrumbs[_pageActive],
      onMenuSelected: _ouvrirPage,
      onDeconnexion: _seDeconnecter,
      child: IndexedStack(index: _pageActive, children: pages),
    );
  }
}
