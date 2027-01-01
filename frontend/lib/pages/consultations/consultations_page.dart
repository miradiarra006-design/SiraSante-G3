import 'package:flutter/material.dart';

import '../../services/activite_service.dart';
import '../../services/stockage_local.dart';
import '../../services/utilisateur_service.dart';
import '../../services/uuid_local.dart';

/// US06 : module Consultations. Le soignant retrouve le patient par son
/// téléphone, puis enregistre la consultation avec sa date réelle de passage
/// (distincte de la date prévue) et le numéro du ticket payé (RG03).
class ConsultationsPage extends StatefulWidget {
  final UtilisateurService service;

  /// Patient déjà choisi, quand on vient de sa fiche.
  final Map<String, String>? patientInitial;

  const ConsultationsPage({
    super.key,
    required this.service,
    this.patientInitial,
  });

  @override
  State<ConsultationsPage> createState() => _ConsultationsPageState();
}

class _ConsultationsPageState extends State<ConsultationsPage> {
  static const Color bleuFonce = Color(0xFF0B2442);
  static const Color bleu = Color(0xFF123B68);
  static const Color fond = Color(0xFFF4F8FC);
  static const Color bordure = Color(0xFFDCE5EF);
  static const Color texteSecondaire = Color(0xFF64748B);
  static const Color vert = Color(0xFF26966B);

  late final ActiviteService api = ActiviteService(widget.service);

  final telephone = TextEditingController();
  final ticket = TextEditingController();
  final motif = TextEditingController();
  final constantes = TextEditingController();
  final diagnostic = TextEditingController();

  List<Map<String, String>> resultats = [];
  Map<String, String>? patient;
  List<Map<String, dynamic>> historique = [];

  DateTime dateReelle = DateTime.now();
  DateTime? datePrevue;

  bool recherche = false;
  bool envoi = false;
  String? erreur;
  String? succes;

  // --- Mode hors ligne (US07) ---
  final StockageLocal stockage = StockageLocal();
  int enAttente = 0;
  bool synchronisation = false;
  bool horsLigne = false;
  List<String> problemes = [];
  Set<String> refusees = {};

  @override
  void initState() {
    super.initState();
    actualiserFileAttente(synchroniserAuto: true);

    if (widget.patientInitial != null) {
      choisirPatient(widget.patientInitial!);
    }
  }

  @override
  void dispose() {
    telephone.dispose();
    ticket.dispose();
    motif.dispose();
    constantes.dispose();
    diagnostic.dispose();
    super.dispose();
  }

  String _deuxChiffres(int n) => n.toString().padLeft(2, '0');

  String formaterDate(DateTime d) =>
      '${_deuxChiffres(d.day)}/${_deuxChiffres(d.month)}/${d.year}';

  String formaterDateHeure(DateTime d) =>
      '${formaterDate(d)} ${_deuxChiffres(d.hour)}:${_deuxChiffres(d.minute)}';

  String dateIso(DateTime d) =>
      '${d.year}-${_deuxChiffres(d.month)}-${_deuxChiffres(d.day)}';

  bool estErreurReseau(Object e) {
    if (e is ErreurActivite) return e.reseau;

    final texte = e.toString();

    return texte.contains('Connexion au serveur impossible') ||
        texte.contains('ne répond pas');
  }

  Future<void> chercherPatient() async {
    final numero = telephone.text.trim();

    if (!RegExp(r'^[0-9]{8}$').hasMatch(numero)) {
      setState(() => erreur = 'Saisissez un numéro valide de 8 chiffres.');
      return;
    }

    setState(() {
      recherche = true;
      erreur = null;
      succes = null;
      patient = null;
      historique = [];
    });

    try {
      final liste = await widget.service.rechercherPatients(numero);

      await stockage.memoriserPatients(liste);

      if (!mounted) return;

      setState(() {
        resultats = liste;
        recherche = false;
        horsLigne = false;
        if (liste.isEmpty) erreur = 'Aucun patient avec ce numéro.';
      });
    } catch (e) {
      if (!mounted) return;

      if (estErreurReseau(e)) {
        // Hors ligne : on retrouve les patients déjà consultés sur cet appareil.
        final locaux = await stockage.patientsParTelephone(numero);

        if (!mounted) return;

        setState(() {
          resultats = locaux;
          recherche = false;
          horsLigne = true;
          erreur = locaux.isEmpty
              ? "Hors ligne : ce patient n'a jamais été consulté sur cet appareil."
              : null;
        });

        return;
      }

      setState(() {
        erreur = e.toString();
        recherche = false;
      });
    }
  }

  Future<void> choisirPatient(Map<String, String> choisi) async {
    setState(() {
      // La saisie et l'historique d'un autre patient ne doivent pas rester.
      viderFormulaire();
      historique = [];
      patient = choisi;
      erreur = null;
      succes = null;
    });

    await chargerHistorique();
  }

  void annulerSaisie() {
    setState(() {
      viderFormulaire();
      patient = null;
      historique = [];
      erreur = null;
      succes = null;
    });
  }

  Future<void> chargerHistorique() async {
    final id = int.tryParse(patient?['id'] ?? '');

    if (id == null) return;

    try {
      final liste = await api.listerConsultations(id);

      // Ignore la réponse si le patient a changé entre-temps.
      if (!mounted || int.tryParse(patient?['id'] ?? '') != id) return;

      setState(() => historique = liste);
    } on ErreurActivite {
      // L'historique est facultatif : une erreur ne bloque pas la saisie.
    }
  }

  Future<void> choisirDateReelle() async {
    final jour = await showDatePicker(
      context: context,
      initialDate: dateReelle,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now(),
    );

    if (jour == null || !mounted) return;

    final heure = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(dateReelle),
    );

    if (heure == null || !mounted) return;

    setState(() {
      dateReelle = DateTime(
        jour.year,
        jour.month,
        jour.day,
        heure.hour,
        heure.minute,
      );
    });
  }

  Future<void> choisirDatePrevue() async {
    final maintenant = DateTime.now();

    final jour = await showDatePicker(
      context: context,
      initialDate: datePrevue ?? maintenant,
      firstDate: maintenant.subtract(const Duration(days: 90)),
      lastDate: maintenant.add(const Duration(days: 90)),
    );

    if (jour != null && mounted) setState(() => datePrevue = jour);
  }

  void viderFormulaire() {
    ticket.clear();
    motif.clear();
    constantes.clear();
    diagnostic.clear();
    dateReelle = DateTime.now();
    datePrevue = null;
  }

  Future<void> enregistrer() async {
    final id = int.tryParse(patient?['id'] ?? '');

    if (id == null) return;

    if (ticket.text.trim().isEmpty || motif.text.trim().isEmpty) {
      setState(
        () => erreur = 'Le numéro de ticket et le motif sont obligatoires.',
      );
      return;
    }

    // L'uuid est créé ici, sur l'appareil : si l'envoi est interrompu puis
    // refait, le serveur reconnaît la consultation et ne la duplique pas.
    final donnees = <String, dynamic>{
      'uuid': genererUuid(),
      'patient': id,
      'ticket_numero': ticket.text.trim(),
      'motif': motif.text.trim(),
      'constantes': constantes.text.trim(),
      'diagnostic': diagnostic.text.trim(),
      'date_reelle': dateReelle.toUtc().toIso8601String(),
      'modifie_le': DateTime.now().toUtc().toIso8601String(),
      if (datePrevue != null) 'date_prevue': dateIso(datePrevue!),
    };

    setState(() {
      envoi = true;
      erreur = null;
      succes = null;
    });

    try {
      final resultat = await api.creerConsultation(donnees);

      if (!mounted) return;

      final ecart = resultat['ecart_jours'];

      setState(() {
        viderFormulaire();
        envoi = false;
        succes = ecart is int && ecart > 0
            ? 'Consultation enregistrée : le patient est venu $ecart jour(s) après la date prévue.'
            : 'Consultation enregistrée.';
      });

      await chargerHistorique();
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      if (e.reseau) {
        // Pas de réseau : la consultation est gardée sur l'appareil.
        await stockage.ajouterALaFile(donnees);

        if (!mounted) return;

        setState(() {
          viderFormulaire();
          envoi = false;
          succes =
              'Pas de réseau : consultation enregistrée sur cet appareil. '
              'Elle sera envoyée dès le retour de la connexion.';
        });

        await actualiserFileAttente();

        return;
      }

      setState(() {
        erreur = e.message;
        envoi = false;
      });
    }
  }

  Future<void> actualiserFileAttente({bool synchroniserAuto = false}) async {
    final file = await stockage.fileAttente();

    if (!mounted) return;

    setState(() => enAttente = file.length);

    if (synchroniserAuto && file.isNotEmpty) {
      await synchroniser(silencieux: true);
    }
  }

  String _detail(dynamic detail) {
    if (detail is Map) {
      return detail.entries
          .map((e) =>
              '${e.key} : ${e.value is List ? (e.value as List).join(' ') : e.value}')
          .join(' ; ');
    }

    return '$detail';
  }

  /// Envoie la file d'attente au serveur. Les consultations acceptées sont
  /// retirées de la file ; les refusées restent visibles avec leur motif.
  Future<void> synchroniser({bool silencieux = false}) async {
    if (synchronisation) return;

    final file = await stockage.fileAttente();

    if (file.isEmpty || !mounted) return;

    setState(() {
      synchronisation = true;
      problemes = [];
    });

    try {
      final resultats = await api.synchroniserConsultations(file);

      final restantes = <Map<String, dynamic>>[];
      final nouveauxProblemes = <String>[];
      final nouvellesRefusees = <String>{};
      var envoyees = 0;

      for (final element in file) {
        final resultat = resultats.firstWhere(
          (r) => r['uuid'] == element['uuid'],
          orElse: () => <String, dynamic>{},
        );

        final statut = resultat['statut'];

        if (statut == 'cree' || statut == 'mis_a_jour' || statut == 'ignore') {
          envoyees++;

          if (statut == 'ignore' && resultat['detail'] != 'Déjà synchronisée.') {
            nouveauxProblemes.add(
              '${element['motif']} : ${_detail(resultat['detail'])}',
            );
          }
        } else {
          restantes.add(element);
          nouvellesRefusees.add('${element['uuid']}');
          nouveauxProblemes.add(
            '${element['motif']} : ${_detail(resultat['detail'] ?? 'refusée par le serveur')}',
          );
        }
      }

      await stockage.remplacerFileAttente(restantes);

      if (!mounted) return;

      setState(() {
        problemes = nouveauxProblemes;
        refusees = nouvellesRefusees;
        if (envoyees > 0) {
          succes = '$envoyees consultation(s) envoyée(s) au serveur.';
        }
      });
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      if (!silencieux) {
        setState(() {
          erreur = e.reseau
              ? 'Toujours pas de réseau : les consultations restent sur cet appareil.'
              : e.message;
        });
      }
    }

    if (!mounted) return;

    setState(() => synchronisation = false);

    await actualiserFileAttente();
  }

  Future<void> supprimerRefusees() async {
    final file = await stockage.fileAttente();

    file.removeWhere((element) => refusees.contains('${element['uuid']}'));

    await stockage.remplacerFileAttente(file);

    if (!mounted) return;

    setState(() {
      refusees = {};
      problemes = [];
    });

    await actualiserFileAttente();
  }

  Future<void> valider(Map<String, dynamic> consultation) async {
    try {
      await api.validerConsultation(consultation['id'] as int);

      if (!mounted) return;

      await chargerHistorique();
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      setState(() => erreur = e.message);
    }
  }

  // ---------------------------------------------------------------------------
  // Interface
  // ---------------------------------------------------------------------------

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

  Widget _carte(String titre, List<Widget> contenu) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _decorationCarte(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titre,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: bleuFonce,
            ),
          ),
          const SizedBox(height: 16),
          ...contenu,
        ],
      ),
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

  InputDecoration _decorationChamp({String? hint, IconData? icone}) {
    final contour = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: bordure),
    );

    return InputDecoration(
      isDense: true,
      hintText: hint,
      prefixIcon: icone == null ? null : Icon(icone, size: 20),
      border: contour,
      enabledBorder: contour,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 12,
      ),
    );
  }

  ButtonStyle _stylePrincipal() {
    return FilledButton.styleFrom(
      backgroundColor: bleuFonce,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 44),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  ButtonStyle _styleSecondaire() {
    return OutlinedButton.styleFrom(
      foregroundColor: bleuFonce,
      side: const BorderSide(color: bordure),
      minimumSize: const Size(0, 44),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  Widget _champ(TextEditingController c, String libelle, {int lignes = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _libelle(libelle),
          TextField(
            controller: c,
            maxLines: lignes,
            decoration: _decorationChamp(),
          ),
        ],
      ),
    );
  }

  Widget _message(String texte, Color couleur, IconData icone) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: couleur.withAlpha(20),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(icone, color: couleur, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(texte, style: TextStyle(color: couleur))),
        ],
      ),
    );
  }

  Widget _bandeauHorsLigne() {
    if (enAttente == 0 && !horsLigne && problemes.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        border: Border.all(color: const Color(0xFFE8B94A)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (horsLigne)
            const Text(
              'Mode hors ligne : la recherche ne trouve que les patients déjà consultés sur cet appareil.',
            ),
          if (enAttente > 0)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$enAttente consultation(s) en attente d\'envoi',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton(
                  style: _stylePrincipal(),
                  onPressed: synchronisation ? null : () => synchroniser(),
                  child: Text(synchronisation ? 'Envoi...' : 'Synchroniser'),
                ),
              ],
            ),
          for (final probleme in problemes)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(probleme, style: const TextStyle(color: Colors.red)),
            ),
          if (refusees.isNotEmpty)
            TextButton(
              onPressed: supprimerRefusees,
              child: const Text('Supprimer les consultations refusées'),
            ),
        ],
      ),
    );
  }

  Widget _recherche() {
    return _carte('Rechercher un patient', [
      _libelle('Téléphone du patient'),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: telephone,
              keyboardType: TextInputType.phone,
              decoration: _decorationChamp(
                hint: 'Numéro à 8 chiffres',
                icone: Icons.search,
              ),
              onSubmitted: (_) => chercherPatient(),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            style: _stylePrincipal(),
            onPressed: recherche || envoi ? null : chercherPatient,
            child: Text(recherche ? 'Recherche...' : 'Rechercher'),
          ),
        ],
      ),
      if (patient == null)
        for (final p in resultats) ...[
          const Divider(color: bordure, height: 24),
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: fond,
                child: Icon(Icons.person_outline, color: bleu),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p['prenom'] ?? ''} ${p['nom'] ?? ''}'.trim(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: bleuFonce,
                      ),
                    ),
                    Text(
                      '${p['numero_dossier'] ?? ''} · ${p['telephone'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: texteSecondaire,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                style: _styleSecondaire(),
                onPressed: () => choisirPatient(p),
                child: const Text('Consulter'),
              ),
            ],
          ),
        ],
    ]);
  }

  Widget _boutonDate(IconData icone, String texte, VoidCallback action) {
    return OutlinedButton.icon(
      style: _styleSecondaire(),
      onPressed: envoi ? null : action,
      icon: Icon(icone, size: 18),
      label: Text(texte),
    );
  }

  Widget _formulaire() {
    final nom = '${patient!['prenom'] ?? ''} ${patient!['nom'] ?? ''}'.trim();

    return _carte('Détails de la consultation', [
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
              nom,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: bleuFonce,
              ),
            ),
            Text(
              'Dossier ${patient!['numero_dossier'] ?? ''}',
              style: const TextStyle(color: texteSecondaire),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          _boutonDate(
            Icons.access_time,
            'Date réelle : ${formaterDateHeure(dateReelle)}',
            choisirDateReelle,
          ),
          _boutonDate(
            Icons.event,
            datePrevue == null
                ? 'Date prévue (facultative)'
                : 'Date prévue : ${formaterDate(datePrevue!)}',
            choisirDatePrevue,
          ),
        ],
      ),
      const SizedBox(height: 16),
      _champ(ticket, 'N° du ticket payé'),
      _champ(motif, 'Motif de la consultation'),
      _champ(
        constantes,
        'Constantes (température, tension, poids...)',
        lignes: 2,
      ),
      _champ(diagnostic, 'Diagnostic', lignes: 3),
      const Divider(color: bordure),
      const SizedBox(height: 10),
      Row(
        children: [
          OutlinedButton(
            style: _styleSecondaire(),
            onPressed: envoi ? null : annulerSaisie,
            child: const Text('Annuler'),
          ),
          const Spacer(),
          FilledButton(
            style: _stylePrincipal(),
            onPressed: envoi ? null : enregistrer,
            child: Text(
              envoi ? 'Enregistrement...' : 'Enregistrer la consultation',
            ),
          ),
        ],
      ),
    ]);
  }

  Widget _ligneHistorique(
    Widget date,
    Widget motifConsultation,
    Widget statut,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Row(
        children: [
          Expanded(flex: 3, child: date),
          const SizedBox(width: 8),
          Expanded(flex: 4, child: motifConsultation),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Align(alignment: Alignment.centerRight, child: statut),
          ),
        ],
      ),
    );
  }

  Widget _historique() {
    const styleEnTete = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.bold,
      color: bleuFonce,
    );

    return _carte('Consultations du patient', [
      Container(
        color: fond,
        child: _ligneHistorique(
          const Text('Date', style: styleEnTete),
          const Text('Motif', style: styleEnTete),
          const Text('Statut', style: styleEnTete),
        ),
      ),
      if (historique.isEmpty)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text(
              patient == null
                  ? 'Sélectionnez un patient pour voir ses consultations.'
                  : 'Aucune consultation à afficher.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: texteSecondaire),
            ),
          ),
        ),
      for (final c in historique) ...[
        _ligneHistorique(
          Text(
            formaterDateHeure(
              DateTime.parse('${c['date_reelle']}').toLocal(),
            ),
          ),
          Text('${c['motif']}'),
          c['statut'] == 'VALIDEE'
              ? const Text(
                  'Validée',
                  style: TextStyle(color: vert, fontWeight: FontWeight.bold),
                )
              : OutlinedButton(
                  style: _styleSecondaire(),
                  onPressed: () => valider(c),
                  child: const Text('Valider'),
                ),
        ),
        const Divider(color: bordure, height: 1),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final saisie = Column(
      children: [
        _recherche(),
        if (patient != null) ...[
          const SizedBox(height: 16),
          _formulaire(),
        ],
      ],
    );

    return Material(
      color: fond,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Consultations - Nouvelle consultation',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: bleuFonce,
              ),
            ),
            const SizedBox(height: 20),
            _bandeauHorsLigne(),
            if (erreur != null)
              _message(erreur!, Colors.red, Icons.error_outline),
            if (succes != null)
              _message(succes!, vert, Icons.check_circle_outline),
            LayoutBuilder(
              builder: (context, contraintes) {
                if (contraintes.maxWidth < 850) {
                  return Column(
                    children: [
                      saisie,
                      const SizedBox(height: 16),
                      _historique(),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: saisie),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: _historique()),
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
