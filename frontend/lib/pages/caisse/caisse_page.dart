import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/activite_service.dart';
import '../../services/utilisateur_service.dart';
import 'cloture_caisse_page.dart';

import 'dart:async';

class CaissePage extends StatefulWidget {
  final UtilisateurService service;

  /// Action du bouton « Clôturer la session ».
  /// Tant qu'elle n'est pas fournie, le bouton reste désactivé.
  final Future<void> Function()? onCloturerSession;

  /// Impression du reçu après un paiement réussi.
  /// Tant qu'elle n'est pas fournie, le bouton ne mentionne pas l'impression.
  final Future<void> Function(Map<String, dynamic> ticket, int montantRecu)?
  onImprimerRecu;

  const CaissePage({
    super.key,
    required this.service,
    this.onCloturerSession,
    this.onImprimerRecu,
  });

  @override
  State<CaissePage> createState() => _CaissePageState();
}

class _CaissePageState extends State<CaissePage> {
  static const Color bleuFonce = Color(0xFF0B2442);
  static const Color bleu = Color(0xFF123B68);
  static const Color fond = Color(0xFFF4F8FC);
  static const Color bordure = Color(0xFFDCE5EF);
  static const Color texteSecondaire = Color(0xFF64748B);
  static const Color vert = Color(0xFF26966B);

  // À adapter au nom du champ renvoyé par votre API.

  late final ActiviteService api = ActiviteService(widget.service);
  final TextEditingController montantRecuController = TextEditingController();
  final TextEditingController recherchePatientController =
      TextEditingController();

  Timer? debounceRecherche;

  List<Map<String, dynamic>> patientsTrouves = [];
  List<Map<String, dynamic>> ticketsPatient = [];

  Map<String, dynamic>? patientSelectionne;

  bool rechercheEnCours = false;
  List<Map<String, dynamic>> ticketsEnAttente = [];
  List<Map<String, dynamic>> ticketsPayes = [];

  Map<String, dynamic>? ticketSelectionne;
  // Informations de la session active récupérées depuis le serveur.
  Map<String, dynamic>? sessionActive;

  DateTime? sessionOuverteLe;
  int? soldeInitial;
  int? totalEncaisse;
  int? totalSorties;

  bool chargement = true;
  bool paiementEnCours = false;
  String? erreur;

  @override
  void initState() {
    super.initState();
    charger();
  }

  @override
  void dispose() {
    debounceRecherche?.cancel();
    recherchePatientController.dispose();
    montantRecuController.dispose();
    super.dispose();
  }

  // Chargement des tickets en attente et des tickets déjà payés.
  Future<void> charger() async {
    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final resultats = await Future.wait<dynamic>([
        api.listerTickets(statut: 'EN_ATTENTE'),
        api.listerTickets(statut: 'PAYE'),
        api.listerSessions(),
      ]);

      final attente = resultats[0] as List<Map<String, dynamic>>;
      final payes = resultats[1] as List<Map<String, dynamic>>;
      final sessions = resultats[2] as List<Map<String, dynamic>>;

      final sessionsOuvertes = sessions.where((s) => s['statut'] == 'OUVERTE');

      final session = sessionsOuvertes.isEmpty ? null : sessionsOuvertes.first;

      if (!mounted) return;

      setState(() {
        ticketsEnAttente = attente;
        ticketsPayes = payes;

        sessionActive = session;

        if (session != null) {
          sessionOuverteLe = DateTime.tryParse('${session['dateOuverture']}')
              ?.toLocal();

          soldeInitial = (session['soldeInitial'] as num?)?.toInt() ?? 0;
          totalEncaisse = (session['totalEntrees'] as num?)?.toInt() ?? 0;
          totalSorties = (session['totalSorties'] as num?)?.toInt() ?? 0;
        } else {
          sessionOuverteLe = null;
          soldeInitial = null;
          totalEncaisse = null;
          totalSorties = null;
        }

        final ancienId = ticketSelectionne?['id'];

        final correspondances = ticketsEnAttente.where(
          (t) => t['id'] == ancienId,
        );

        if (correspondances.isNotEmpty) {
          ticketSelectionne = correspondances.first;
        } else {
          ticketSelectionne = ticketsEnAttente.isEmpty
              ? null
              : ticketsEnAttente.first;
          montantRecuController.clear();
        }

        chargement = false;
      });
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.reseau ? 'Impossible de contacter le serveur.' : e.message;
        chargement = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = 'Erreur lors du chargement de la caisse : $e';
        chargement = false;
      });
    }
  }

  // Recherche les patients par nom, prénom, téléphone ou dossier.
  void rechercherPatient(String recherche) {
    debounceRecherche?.cancel();

    if (recherche.trim().isEmpty) {
      setState(() {
        patientsTrouves = [];
        patientSelectionne = null;
        ticketsPatient = [];
        ticketSelectionne = null;
        montantRecuController.clear();
      });
      return;
    }

    debounceRecherche = Timer(const Duration(milliseconds: 400), () async {
      try {
        setState(() => rechercheEnCours = true);

        final resultats = await api.rechercherPatients(recherche.trim());

        if (!mounted) return;

        setState(() {
          patientsTrouves = resultats;
          rechercheEnCours = false;
        });
      } catch (e) {
        if (!mounted) return;

        setState(() {
          rechercheEnCours = false;
          patientsTrouves = [];
        });

        _message('Erreur pendant la recherche des patients.', Colors.red);
      }
    });
  }

  // Sélectionne un patient et récupère tous ses tickets impayés.
  Future<void> selectionnerPatient(Map<String, dynamic> patient) async {
    setState(() {
      patientSelectionne = patient;
      ticketsPatient = [];
      ticketSelectionne = null;
      montantRecuController.clear();
      chargement = true;
      patientsTrouves = [];
    });

    try {
      final patientId = (patient['id'] as num).toInt();

      final resultats = await Future.wait([
        api.listerTickets(patientId: patientId, statut: 'EN_ATTENTE'),
        api.listerTickets(patientId: patientId, statut: 'DIFFERE'),
      ]);

      if (!mounted) return;

      final tousLesTickets = <Map<String, dynamic>>[
        ...resultats[0],
        ...resultats[1],
      ];

      // Éviter les doublons.
      final ids = <dynamic>{};

      final ticketsUniques = tousLesTickets
          .where((ticket) => ids.add(ticket['id']))
          .toList();

      setState(() {
        ticketsPatient = ticketsUniques;
        ticketSelectionne = ticketsUniques.isEmpty
            ? null
            : ticketsUniques.first;
        chargement = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => chargement = false);

      _message(
        'Impossible de récupérer les tickets de ce patient.',
        Colors.red,
      );
    }
  }

  int _montant(Map<String, dynamic> ticket) {
    final valeur = ticket['montant_applique'];

    if (valeur is num) return valeur.toInt();

    return num.tryParse(valeur.toString())?.toInt() ?? 0;
  }

  int get _montantRecu => int.tryParse(montantRecuController.text) ?? 0;

  String _formaterMontant(int montant) {
    return montant.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
  }

  String _fcfa(int? montant) =>
      montant == null ? '—' : '${_formaterMontant(montant)} FCFA';

  String _deux(int n) => n.toString().padLeft(2, '0');

  String _formaterSession(DateTime? date) {
    if (date == null) return '—';

    return '${_deux(date.day)}/${_deux(date.month)}/${date.year} '
        'à ${_deux(date.hour)}:${_deux(date.minute)}';
  }

  String _heure(Map<String, dynamic> ticket) {
    final paiements = ticket['paiements'];

    if (paiements is! List || paiements.isEmpty) {
      return '—';
    }

    final dernierPaiement = paiements.last;

    if (dernierPaiement is! Map) {
      return '—';
    }

    final date = DateTime.tryParse('${dernierPaiement['date_paiement']}')
        ?.toLocal();

    if (date == null) return '—';

    return '${_deux(date.hour)}:${_deux(date.minute)}';
  }

  void _annuler() {
    setState(() {
      ticketSelectionne = null;
      montantRecuController.clear();
    });
  }

  void _message(String texte, Color couleur) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(texte), backgroundColor: couleur));
  }

  // Encaissement d'un ticket.
  Future<void> encaisser(Map<String, dynamic> ticket) async {
    final montant = _montant(ticket);
    final recu = _montantRecu;

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Confirmer le paiement'),
        content: Text(
          'Patient : ${ticket['patient_nom'] ?? 'Patient'}\n\n'
          'Prestation : ${ticket['tarif_libelle'] ?? 'Consultation'}\n\n'
          'Montant à payer : ${_fcfa(montant)}\n'
          'Montant reçu : ${_fcfa(recu)}\n'
          'Monnaie à rendre : ${_fcfa(recu - montant)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: bleu),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirme != true || !mounted) return;

    setState(() => paiementEnCours = true);

    try {
      await api.payerTicket(ticket['id'] as int, montant);

      if (!mounted) return;

      _message('Paiement enregistré avec succès.', vert);

      // Une erreur d'impression ne doit pas faire croire
      // que le paiement a échoué.
      try {
        await widget.onImprimerRecu?.call(ticket, recu);
      } catch (_) {
        if (mounted) {
          _message(
            'Paiement enregistré, mais le reçu n\'a pas pu être imprimé.',
            Colors.orange,
          );
        }
      }

      if (!mounted) return;

      setState(() {
        ticketSelectionne = null;
        montantRecuController.clear();
      });

      await charger();

      // Conserver le patient sélectionné et actualiser ses tickets.
      if (mounted && patientSelectionne != null) {
        await selectionnerPatient(patientSelectionne!);
      }
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      _message(
        e.reseau
            ? 'Connexion impossible. Vérifiez si le paiement a été enregistré.'
            : e.message,
        Colors.red,
      );
    } finally {
      if (mounted) {
        setState(() => paiementEnCours = false);
      }
    }
  }

  BoxDecoration _decorationCarte() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: bordure),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F0B2442),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    );
  }

  InputDecoration _decorationChamp({String? hint, Widget? prefixe}) {
    final contour = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: bordure),
    );

    return InputDecoration(
      isDense: true,
      hintText: hint,
      prefixIcon: prefixe,
      border: contour,
      enabledBorder: contour,
      disabledBorder: contour,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  Widget _libelle(String texte) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        texte,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: bleuFonce,
        ),
      ),
    );
  }

  Widget _titreSection(String titre) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        titre,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: bleuFonce,
        ),
      ),
    );
  }

  Widget _carteStatistique(String titre, String valeur) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _decorationCarte(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$titre :',
            style: const TextStyle(fontSize: 13, color: texteSecondaire),
          ),
          const SizedBox(height: 6),
          Text(
            valeur,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: bleuFonce,
            ),
          ),
        ],
      ),
    );
  }

  Future<int?> _demanderSoldeInitial() async {
    final controller = TextEditingController();

    final resultat = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ouvrir une nouvelle session'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Indiquez le montant réellement présent '
              'dans la caisse au début de la journée.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Solde initial',
                suffixText: 'FCFA',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final montant = int.tryParse(controller.text);

              if (montant == null || montant < 0) return;

              Navigator.pop(ctx, montant);
            },
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    controller.dispose();
    return resultat;
  }

  Future<void> ouvrirNouvelleSession() async {
    if (paiementEnCours || chargement) return;

    final solde = await _demanderSoldeInitial();

    if (solde == null || !mounted) return;

    try {
      setState(() => paiementEnCours = true);

      await api.ouvrirSession(soldeInitial: solde);

      if (!mounted) return;

      _message('Session ouverte avec un solde initial de $solde FCFA.', vert);

      await charger();
    } on ErreurActivite catch (e) {
      if (!mounted) return;
      _message(e.message, Colors.red);
    } catch (e) {
      if (!mounted) return;
      _message('Impossible d’ouvrir la session : $e', Colors.red);
    } finally {
      if (mounted) {
        setState(() => paiementEnCours = false);
      }
    }
  }

  Future<void> cloturerSession() async {
    if (sessionActive == null || paiementEnCours) return;

    final resultat = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ClotureCaissePage(
          service: widget.service,
          session: Map<String, dynamic>.from(sessionActive!),
        ),
      ),
    );

    if (!mounted) return;

    if (resultat == true) {
      await charger();

      if (!mounted) return;

      _message(
        'Session clôturée. Vous pouvez ouvrir une nouvelle session.',
        vert,
      );
    }
  }

  Future<void> enregistrerSortieCaisse() async {
    if (sessionActive == null || paiementEnCours) return;

    final montantController = TextEditingController();
    final motifController = TextEditingController();

    final resultat = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enregistrer une sortie de caisse'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: montantController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Montant à retirer',
                suffixText: 'FCFA',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: motifController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Motif de la sortie',
                hintText: 'Exemple : achat de fournitures',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final montant = int.tryParse(montantController.text);
              final motif = motifController.text.trim();

              if (montant == null || montant <= 0 || motif.isEmpty) {
                return;
              }

              Navigator.pop(ctx, {'montant': montant, 'motif': motif});
            },
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    montantController.dispose();
    motifController.dispose();

    if (resultat == null || !mounted) return;

    try {
      setState(() => paiementEnCours = true);

      final sessionId = (sessionActive!['id'] as num).toInt();

      await api.enregistrerSortie(
        sessionId,
        resultat['montant'] as int,
        resultat['motif'] as String,
      );

      if (!mounted) return;

      _message('Sortie de caisse enregistrée avec succès.', vert);

      await charger();
    } on ErreurActivite catch (e) {
      if (!mounted) return;
      _message(e.message, Colors.red);
    } catch (e) {
      if (!mounted) return;
      _message('Impossible d’enregistrer la sortie : $e', Colors.red);
    } finally {
      if (mounted) {
        setState(() => paiementEnCours = false);
      }
    }
  }

  Widget _construireEnTete() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Encaissement - Nouveau paiement',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: bleuFonce,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Actualiser',
          onPressed: chargement || paiementEnCours ? null : charger,
          icon: const Icon(Icons.refresh, color: bleu),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: paiementEnCours || chargement
              ? null
              : sessionActive == null
              ? ouvrirNouvelleSession
              : cloturerSession,
          icon: Icon(
            sessionActive == null ? Icons.play_arrow : Icons.lock_outline,
            size: 18,
          ),
          label: Text(
            sessionActive == null
                ? 'Ouvrir une session'
                : 'Clôturer la session',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: bleuFonce,
            backgroundColor: Colors.white,
            side: const BorderSide(color: bordure),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        if (sessionActive != null) ...[
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: paiementEnCours || chargement
                ? null
                : enregistrerSortieCaisse,
            icon: const Icon(Icons.money_off, size: 18),
            label: const Text('Sortie de caisse'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              backgroundColor: Colors.white,
              side: const BorderSide(color: Colors.red),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _construireStatistiques() {
    final cartes = [
      _carteStatistique('Session active', _formaterSession(sessionOuverteLe)),
      _carteStatistique('Solde initial', _fcfa(soldeInitial)),
      _carteStatistique('Total encaissé', _fcfa(totalEncaisse)),
      _carteStatistique('Total sorties', _fcfa(totalSorties)),
    ];

    return LayoutBuilder(
      builder: (context, contraintes) {
        final largeur = contraintes.maxWidth;
        final colonnes = largeur >= 850
            ? 4
            : largeur >= 500
            ? 2
            : 1;
        final largeurCarte = (largeur - (colonnes - 1) * 12) / colonnes;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final carte in cartes)
              SizedBox(width: largeurCarte, child: carte),
          ],
        );
      },
    );
  }

  // Partie gauche : détails du paiement.
  Widget _construirePaiement() {
    final ticket = ticketSelectionne;
    final montant = ticket == null ? 0 : _montant(ticket);
    final recuSuffisant = _montantRecu >= montant;
    final monnaie = ticket != null && recuSuffisant
        ? _montantRecu - montant
        : null;
    final peutPayer =
        ticket != null &&
        sessionActive != null &&
        recuSuffisant &&
        !paiementEnCours &&
        !chargement;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _decorationCarte(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titreSection('Détails du paiement'),

          _libelle('Rechercher un patient'),

          TextField(
            controller: recherchePatientController,
            enabled: !paiementEnCours,
            onChanged: rechercherPatient,
            decoration: _decorationChamp(
              hint: 'Nom, prénom, téléphone ou numéro de dossier',
              prefixe: const Icon(Icons.search, size: 20),
            ),
          ),

          if (rechercheEnCours)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),

          if (patientsTrouves.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: const BoxConstraints(maxHeight: 180),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: bordure),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: patientsTrouves.length,
                itemBuilder: (context, index) {
                  final patient = patientsTrouves[index];

                  return ListTile(
                    dense: true,
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(
                      '${patient['nom'] ?? ''} ${patient['prenom'] ?? ''}',
                    ),
                    subtitle: Text(
                      'Dossier : ${patient['numero_dossier'] ?? 'Non renseigné'}',
                    ),
                    onTap: paiementEnCours
                        ? null
                        : () => selectionnerPatient(patient),
                  );
                },
              ),
            ),

          if (patientSelectionne != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: fond,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: bordure),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${patientSelectionne!['nom'] ?? ''} '
                    '${patientSelectionne!['prenom'] ?? ''}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: bleuFonce,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Dossier : ${patientSelectionne!['numero_dossier'] ?? '—'}',
                  ),
                  Text(
                    'Téléphone : ${patientSelectionne!['telephone'] ?? '—'}',
                  ),
                  Text(
                    'Autre contact : ${patientSelectionne!['autre_contact'] ?? '—'}',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            _libelle('Ticket à encaisser'),

            DropdownButtonFormField<int>(
              key: ValueKey(
                'tickets_${patientSelectionne!['id']}_${ticketSelectionne?['id']}',
              ),
              initialValue: ticketSelectionne?['id'] as int?,
              isExpanded: true,
              decoration: _decorationChamp(
                hint: ticketsPatient.isEmpty
                    ? 'Aucun ticket impayé'
                    : 'Sélectionner un ticket',
              ),
              items: [
                for (final element in ticketsPatient)
                  DropdownMenuItem<int>(
                    value: (element['id'] as num).toInt(),
                    child: Text(
                      '${element['tarif_libelle'] ?? 'Prestation'} - '
                      '${_fcfa(_montant(element))} '
                      '[${element['statut']}]',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: paiementEnCours || ticketsPatient.isEmpty
                  ? null
                  : (id) {
                      setState(() {
                        ticketSelectionne = ticketsPatient.firstWhere(
                          (t) => t['id'] == id,
                        );
                        montantRecuController.clear();
                      });
                    },
            ),

            if (ticketsPatient.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Ce patient ne possède aucun ticket impayé.',
                  style: TextStyle(color: texteSecondaire),
                ),
              ),
          ],

          const SizedBox(height: 16),

          _libelle('Type d\'acte'),
          InputDecorator(
            decoration: _decorationChamp(),
            child: Text(
              ticket == null
                  ? 'Aucun acte sélectionné'
                  : '${ticket['tarif_libelle'] ?? 'Consultation'} '
                        '(${_fcfa(montant)})',
              style: const TextStyle(fontSize: 14),
            ),
          ),

          const SizedBox(height: 14),
          const Divider(color: bordure),
          const SizedBox(height: 8),

          Row(
            children: [
              Expanded(child: _libelle('Total à payer')),
              Text(
                _fcfa(ticket == null ? null : montant),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: bleu,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _libelle('Mode de paiement'),
                    InputDecorator(
                      decoration: _decorationChamp(),
                      child: const Text('Espèces'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _libelle('Montant reçu'),
                    TextField(
                      controller: montantRecuController,
                      enabled: ticket != null && !paiementEnCours,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(9),
                      ],
                      onChanged: (_) => setState(() {}),
                      decoration: _decorationChamp().copyWith(
                        suffixText: 'FCFA',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(child: _libelle('Monnaie à rendre')),
              Text(
                _fcfa(monnaie),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: bleuFonce,
                ),
              ),
            ],
          ),

          const Divider(color: bordure),
          const SizedBox(height: 10),

          Row(
            children: [
              OutlinedButton(
                onPressed: ticket == null || paiementEnCours ? null : _annuler,
                style: OutlinedButton.styleFrom(
                  foregroundColor: bleuFonce,
                  side: const BorderSide(color: bordure),
                  minimumSize: const Size(80, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Annuler'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: peutPayer ? () => encaisser(ticket) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: bleuFonce,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      paiementEnCours
                          ? 'Enregistrement...'
                          : widget.onImprimerRecu == null
                          ? 'Enregistrer le paiement'
                          : 'Enregistrer le paiement & Imprimer reçu',
                      textAlign: TextAlign.center,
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

  // Partie droite : dernières transactions.
  Widget _construireTransactions() {
    final transactions = ticketsPayes.take(10).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _decorationCarte(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titreSection('Dernières transactions de la session'),
          LayoutBuilder(
            builder: (context, contraintes) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: contraintes.maxWidth),
                  child: DataTable(
                    columnSpacing: 24,
                    horizontalMargin: 12,
                    headingRowColor: WidgetStateProperty.all(fond),
                    headingTextStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: bleuFonce,
                    ),
                    columns: const [
                      DataColumn(label: Text('Heure')),
                      DataColumn(label: Text('Patient')),
                      DataColumn(label: Text('Type')),
                      DataColumn(label: Text('Montant')),
                      DataColumn(label: Text('Mode')),
                    ],
                    rows: [
                      for (final ticket in transactions)
                        DataRow(
                          cells: [
                            DataCell(Text(_heure(ticket))),
                            DataCell(
                              Text('${ticket['patient_nom'] ?? 'Patient'}'),
                            ),
                            DataCell(
                              Text(
                                '${ticket['tarif_libelle'] ?? 'Consultation'}',
                              ),
                            ),
                            DataCell(Text(_fcfa(_montant(ticket)))),
                            DataCell(
                              Text(() {
                                final paiements = ticket['paiements'];

                                if (paiements is! List || paiements.isEmpty) {
                                  return '—';
                                }

                                final dernier = paiements.last;

                                if (dernier is! Map) return '—';

                                return dernier['mode'] == 'MOBILE_MONEY'
                                    ? 'Mobile Money'
                                    : 'Espèces';
                              }()),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'Aucune transaction enregistrée.',
                  style: TextStyle(color: texteSecondaire),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fond,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _construireEnTete(),
            const SizedBox(height: 20),
            _construireStatistiques(),
            const SizedBox(height: 20),
            if (chargement) const LinearProgressIndicator(),
            if (erreur != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(erreur!, style: const TextStyle(color: Colors.red)),
              ),
            LayoutBuilder(
              builder: (context, contraintes) {
                if (contraintes.maxWidth < 850) {
                  return Column(
                    children: [
                      _construirePaiement(),
                      const SizedBox(height: 16),
                      _construireTransactions(),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: _construirePaiement()),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: _construireTransactions()),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
