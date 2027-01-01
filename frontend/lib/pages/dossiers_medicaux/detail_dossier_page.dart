import 'package:flutter/material.dart';

import '../../services/activite_service.dart';
import '../../services/utilisateur_service.dart';
import '../consultations/consultations_page.dart';

class DetailDossierPage extends StatefulWidget {
  final Map<String, dynamic> patient;
  final UtilisateurService service;

  /// Action de « Modifier la fiche ». Bouton désactivé si non fournie.
  final VoidCallback? onModifier;

  const DetailDossierPage({
    super.key,
    required this.patient,
    required this.service,
    this.onModifier,
  });

  @override
  State<DetailDossierPage> createState() => _DetailDossierPageState();
}

class _DetailDossierPageState extends State<DetailDossierPage> {
  static const Color bleuFonce = Color(0xFF0B2442);
  static const Color bleu = Color(0xFF123B68);
  static const Color fond = Color(0xFFF4F8FC);
  static const Color bordure = Color(0xFFDCE5EF);
  static const Color texteSecondaire = Color(0xFF64748B);
  static const Color vert = Color(0xFF26966B);

  late final ActiviteService api = ActiviteService(widget.service);

  List<Map<String, dynamic>> consultations = [];
  bool chargement = true;
  String? erreur;
  int onglet = 0;

  @override
  void initState() {
    super.initState();
    chargerConsultations();
  }

  Future<void> chargerConsultations() async {
    final id = int.tryParse('${widget.patient['id']}');

    if (id == null) {
      setState(() {
        chargement = false;
        erreur = 'Identifiant du patient manquant.';
      });
      return;
    }

    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final liste = await api.listerConsultations(id);

      if (!mounted) return;

      final triees = List<Map<String, dynamic>>.from(liste)
        ..sort(
          (a, b) => '${b['date_reelle']}'.compareTo('${a['date_reelle']}'),
        );

      setState(() {
        consultations = triees;
        chargement = false;
      });
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.reseau ? 'Impossible de contacter le serveur.' : e.message;
        chargement = false;
      });
    }
  }

  // Valeur d'un champ du patient, ou « Non renseigné ».
  String _valeur(String cle) {
    final texte = widget.patient[cle]?.toString().trim() ?? '';

    return texte.isEmpty ? 'Non renseigné' : texte;
  }

  String _date(Object? valeur) {
    final date = DateTime.tryParse(valeur?.toString() ?? '')?.toLocal();

    if (date == null) return 'Non renseigné';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String get _naissance {
    final date = _date(widget.patient['date_naissance']);
    final age = int.tryParse('${widget.patient['age']}');

    if (age == null) return date;

    return date == 'Non renseigné' ? 'Âge : $age ans' : '$date ($age ans)';
  }

  String get _nomComplet {
    final nom =
        '${widget.patient['nom'] ?? ''} ${widget.patient['prenom'] ?? ''}'
            .trim();

    return nom.isEmpty ? 'Patient' : nom;
  }

  String get _initiales {
    final initiales = _nomComplet
        .split(' ')
        .where((mot) => mot.isNotEmpty)
        .take(2)
        .map((mot) => mot[0].toUpperCase())
        .join();

    return initiales;
  }

  Future<void> _nouvelleConsultation() async {
    final patient = <String, String>{
      for (final entree in widget.patient.entries)
        entree.key: '${entree.value ?? ''}',
    };
    patient['numero_dossier'] =
        '${widget.patient['numero_dossier'] ?? widget.patient['numero'] ?? ''}';

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            backgroundColor: bleuFonce,
            foregroundColor: Colors.white,
            title: const Text('Consultation'),
          ),
          body: ConsultationsPage(
            service: widget.service,
            patientInitial: patient,
          ),
        ),
      ),
    );

    if (mounted) await chargerConsultations();
  }

  BoxDecoration _decoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: bordure),
    );
  }

  Widget _carte(String titre, List<Widget> contenu) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _decoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titre,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: bleuFonce,
            ),
          ),
          const SizedBox(height: 12),
          ...contenu,
        ],
      ),
    );
  }

  Widget _info(String titre, String valeur) {
    return Text.rich(
      TextSpan(
        text: '$titre : ',
        style: const TextStyle(fontSize: 13, color: texteSecondaire),
        children: [
          TextSpan(text: valeur, style: const TextStyle(color: bleuFonce)),
        ],
      ),
    );
  }

  // Informations disposées sur une ou deux colonnes.
  Widget _grille(List<Widget> elements) {
    return LayoutBuilder(
      builder: (context, contraintes) {
        final largeur = contraintes.maxWidth >= 420
            ? (contraintes.maxWidth - 12) / 2
            : contraintes.maxWidth;

        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            for (final element in elements)
              SizedBox(width: largeur, child: element),
          ],
        );
      },
    );
  }

  Widget _enTete() {
    final statut = widget.patient['statut']?.toString();

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Fiche Patient - $_nomComplet',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: bleuFonce,
              ),
            ),
            if (statut != null && statut.isNotEmpty)
              Chip(label: Text('Statut : $statut')),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: widget.onModifier,
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Modifier la fiche'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: bleuFonce),
              onPressed: _nouvelleConsultation,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nouvelle consultation'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _resume() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _decoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 27,
            backgroundColor: const Color(0xFFE5F1FC),
            child: Text(
              _initiales,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: bleu,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _nomComplet,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: bleuFonce,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 22,
                  runSpacing: 6,
                  children: [
                    _info('N° dossier', _valeur('numero')),
                    _info('Né(e) le', _naissance),
                    _info('Sexe', _valeur('sexe')),
                    _info('Téléphone', _valeur('telephone')),
                    _info('Quartier', _valeur('quartier')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _onglets() {
    final titres = [
      'Informations générales',
      'Antécédents médicaux',
      chargement || erreur != null
          ? 'Consultations'
          : 'Consultations (${consultations.length})',
    ];

    return Container(
      width: double.infinity,
      decoration: _decoration(),
      child: Wrap(
        children: [
          for (var i = 0; i < titres.length; i++)
            InkWell(
              onTap: () => setState(() => onglet = i),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2,
                      color: onglet == i ? bleu : Colors.transparent,
                    ),
                  ),
                ),
                child: Text(
                  titres[i],
                  style: TextStyle(
                    color: onglet == i ? bleu : texteSecondaire,
                    fontWeight:
                        onglet == i ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _identite() {
    return _carte('Informations personnelles & Identité', [
      _grille([
        _info('Nom', _valeur('nom')),
        _info('Prénom', _valeur('prenom')),
        _info('Date de naissance', _date(widget.patient['date_naissance'])),
        _info('Sexe', _valeur('sexe')),
        _info('Téléphone', _valeur('telephone')),
        _info('Contact alternatif', _valeur('contact_alternatif')),
        _info('Quartier', _valeur('quartier')),
        _info('Ville', _valeur('ville')),
        _info('Profession', _valeur('profession')),
        _info('Groupe sanguin', _valeur('groupe_sanguin')),
      ]),
    ]);
  }

  Widget _urgence() {
    return _carte('Personne à contacter en cas d\'urgence', [
      _grille([
        _info('Nom', _valeur('urgence_nom')),
        _info('Téléphone', _valeur('urgence_telephone')),
      ]),
    ]);
  }

  Widget _antecedents() {
    return _carte('Antécédents & Alertes', [
      _info('Allergies', _valeur('allergies')),
      const SizedBox(height: 10),
      _info('Maladies chroniques', _valeur('maladies_chroniques')),
      const SizedBox(height: 10),
      _info('Antécédents chirurgicaux', _valeur('antecedents_chirurgicaux')),
    ]);
  }

  Widget _ligne(String date, String motif, String medecin, String statut,
      {bool titre = false}) {
    final style = TextStyle(
      fontSize: 13,
      color: bleuFonce,
      fontWeight: titre ? FontWeight.bold : FontWeight.normal,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text(date, style: style)),
          const SizedBox(width: 6),
          Expanded(flex: 4, child: Text(motif, style: style)),
          const SizedBox(width: 6),
          Expanded(flex: 3, child: Text(medecin, style: style)),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: Text(
              statut,
              style: statut == 'Validée'
                  ? style.copyWith(color: vert, fontWeight: FontWeight.bold)
                  : style,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableauConsultations({int? limite}) {
    final lignes =
        limite == null ? consultations : consultations.take(limite).toList();

    return _carte(
      limite == null ? 'Consultations' : 'Dernières consultations',
      [
        if (chargement)
          const LinearProgressIndicator()
        else if (erreur != null) ...[
          Text(erreur!, style: const TextStyle(color: Colors.red)),
          TextButton(
            onPressed: chargerConsultations,
            child: const Text('Réessayer'),
          ),
        ] else if (lignes.isEmpty)
          const Text(
            'Aucune consultation enregistrée.',
            style: TextStyle(color: texteSecondaire),
          )
        else ...[
          _ligne('Date', 'Motif', 'Médecin', 'Statut', titre: true),
          for (final c in lignes) ...[
            const Divider(height: 1, color: bordure),
            _ligne(
              _date(c['date_reelle']),
              '${c['motif'] ?? '—'}',
              '${c['medecin_nom'] ?? '—'}',
              c['statut'] == 'VALIDEE' ? 'Validée' : 'À valider',
            ),
          ],
        ],
      ],
    );
  }

  Widget _contenu() {
    if (onglet == 1) return _antecedents();
    if (onglet == 2) return _tableauConsultations();

    return LayoutBuilder(
      builder: (context, contraintes) {
        final gauche = Column(
          children: [_identite(), const SizedBox(height: 14), _urgence()],
        );
        final droite = Column(
          children: [
            _antecedents(),
            const SizedBox(height: 14),
            _tableauConsultations(limite: 3),
          ],
        );

        if (contraintes.maxWidth < 850) {
          return Column(
            children: [gauche, const SizedBox(height: 14), droite],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: gauche),
            const SizedBox(width: 14),
            Expanded(child: droite),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fond,
      appBar: AppBar(
        backgroundColor: bleuFonce,
        foregroundColor: Colors.white,
        title: const Text(
          'SiraSanté  |  Dossier patient / Fiche patient',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Patients  ›  Fiche Patient',
              style: TextStyle(fontSize: 13, color: texteSecondaire),
            ),
            const SizedBox(height: 12),
            _enTete(),
            const SizedBox(height: 16),
            _resume(),
            const SizedBox(height: 14),
            _onglets(),
            const SizedBox(height: 14),
            _contenu(),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Retour à la liste des patients'),
            ),
          ],
        ),
      ),
    );
  }
}
