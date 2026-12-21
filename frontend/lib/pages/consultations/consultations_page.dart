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

  const ConsultationsPage({super.key, required this.service});

  @override
  State<ConsultationsPage> createState() => _ConsultationsPageState();
}

class _ConsultationsPageState extends State<ConsultationsPage> {
  static const Color bleu = Color(0xFF123B68);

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
      patient = choisi;
      erreur = null;
      succes = null;
      dateReelle = DateTime.now();
      datePrevue = null;
    });

    await chargerHistorique();
  }

  Future<void> chargerHistorique() async {
    final id = int.tryParse(patient?['id'] ?? '');

    if (id == null) return;

    try {
      final liste = await api.listerConsultations(id);

      if (!mounted) return;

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

    if (heure == null) return;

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

    if (jour != null) setState(() => datePrevue = jour);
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
      setState(() => erreur = 'Le numéro de ticket et le motif sont obligatoires.');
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
          .map((e) => '${e.key} : ${e.value is List ? (e.value as List).join(' ') : e.value}')
          .join(' ; ');
    }

    return '$detail';
  }

  /// Envoie la file d'attente au serveur. Les consultations acceptées sont
  /// retirées de la file ; les refusées restent visibles avec leur motif.
  Future<void> synchroniser({bool silencieux = false}) async {
    if (synchronisation) return;

    final file = await stockage.fileAttente();

    if (file.isEmpty) return;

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

  Widget _champ(TextEditingController c, String libelle, {int lignes = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: lignes,
        decoration: InputDecoration(labelText: libelle),
      ),
    );
  }

  Widget _formulaire() {
    final nom = '${patient!['prenom'] ?? ''} ${patient!['nom'] ?? ''}'.trim();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              nom,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text('Dossier ${patient!['numero_dossier'] ?? ''}'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: choisirDateReelle,
                  icon: const Icon(Icons.access_time),
                  label: Text('Date réelle : ${formaterDateHeure(dateReelle)}'),
                ),
                OutlinedButton.icon(
                  onPressed: choisirDatePrevue,
                  icon: const Icon(Icons.event),
                  label: Text(
                    datePrevue == null
                        ? 'Date prévue (facultative)'
                        : 'Date prévue : ${formaterDate(datePrevue!)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _champ(ticket, 'N° du ticket payé (ex. T-20261214-00001)'),
            _champ(motif, 'Motif de la consultation'),
            _champ(constantes, 'Constantes (température, tension, poids...)', lignes: 2),
            _champ(diagnostic, 'Diagnostic', lignes: 2),
            FilledButton(
              onPressed: envoi ? null : enregistrer,
              child: Text(envoi ? 'Enregistrement...' : 'Enregistrer la consultation'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historique() {
    if (historique.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Text(
          'Consultations du patient',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        for (final c in historique)
          Card(
            child: ListTile(
              title: Text('${c['motif']}'),
              subtitle: Text(
                formaterDateHeure(DateTime.parse('${c['date_reelle']}').toLocal()),
              ),
              trailing: c['statut'] == 'VALIDEE'
                  ? const Chip(label: Text('Validée'))
                  : OutlinedButton(
                      onPressed: () => valider(c),
                      child: const Text('Valider'),
                    ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Consultations',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: bleu),
          ),
          const SizedBox(height: 16),
          _bandeauHorsLigne(),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: telephone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Téléphone du patient (8 chiffres)',
                  ),
                  onSubmitted: (_) => chercherPatient(),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: recherche ? null : chercherPatient,
                child: const Text('Rechercher'),
              ),
            ],
          ),
          if (erreur != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(erreur!, style: const TextStyle(color: Colors.red)),
            ),
          if (succes != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(succes!, style: const TextStyle(color: Colors.green)),
            ),
          const SizedBox(height: 12),
          if (patient == null)
            for (final p in resultats)
              Card(
                child: ListTile(
                  title: Text('${p['prenom']} ${p['nom']}'),
                  subtitle: Text('${p['numero_dossier']} · ${p['telephone']}'),
                  trailing: FilledButton(
                    onPressed: () => choisirPatient(p),
                    child: const Text('Consulter'),
                  ),
                ),
              )
          else ...[
            _formulaire(),
            _historique(),
          ],
        ],
      ),
    );
  }
}
