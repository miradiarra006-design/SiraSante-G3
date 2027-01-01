import 'package:flutter/material.dart';

import '../services/utilisateur_service.dart';
import '../services/activite_service.dart';
import '../widgets/app_shell.dart';
import 'assurance/assurance_dialog.dart';
import 'caisse/ticket_dialog.dart';

/// Contenu de la page « Recherche d'un patient ».
///
/// Ce widget est prévu pour être affiché à l'intérieur de [AppShell] :
/// il ne contient donc ni Scaffold ni AppBar.
class RecherchePatientPage extends StatefulWidget {
  final UtilisateurService service;
  final VoidCallback onNouveauPatient;
  final bool peutEnregistrerPatient;

  /// Vrai pour les rôles autorisés à créer un ticket (US12).
  final bool peutCreerTicket;

  /// Vrai pour les rôles autorisés à vérifier l'assurance (US05).
  final bool peutVerifierAssurance;

  const RecherchePatientPage({
    super.key,
    required this.service,
    required this.onNouveauPatient,
    this.peutCreerTicket = false,
    this.peutVerifierAssurance = false,
    this.peutEnregistrerPatient = false,
  });

  @override
  State<RecherchePatientPage> createState() => RecherchePatientPageState();
}

class RecherchePatientPageState extends State<RecherchePatientPage> {
  final TextEditingController _rechercheController = TextEditingController();

  List<Map<String, dynamic>> _patients = <Map<String, dynamic>>[];
  bool _chargement = true;
  String? _erreur;
  String _requete = '';
  String _ongletActif = 'Tous';
  int _numeroChargement = 0;

  @override
  void initState() {
    super.initState();
    _chargerPatients(initial: true);
  }

  @override
  void dispose() {
    _rechercheController.dispose();
    super.dispose();
  }

  /// Permet au tableau de bord de recharger la liste après un enregistrement.
  Future<void> rafraichir() => _chargerPatients();

  Future<void> _chargerPatients({bool initial = false}) async {
    final numero = ++_numeroChargement;

    if (!initial) {
      setState(() {
        _chargement = true;
        _erreur = null;
      });
    }

    try {
      final donnees = await widget.service.obtenirPatients();

      if (!mounted || numero != _numeroChargement) return;

      final patients = donnees
          .map((patient) => Map<String, dynamic>.from(patient))
          .toList();

      setState(() {
        _patients = patients;
        _chargement = false;
        _erreur = null;
      });
    } catch (_) {
      if (!mounted || numero != _numeroChargement) return;

      setState(() {
        _chargement = false;
        _erreur = 'Impossible de charger les patients. Vérifiez la connexion puis réessayez.';
      });
    }
  }

  List<Map<String, dynamic>> get _resultatsFiltres {
    final requete = _requete.trim().toLowerCase();
    if (requete.isEmpty) return _patients;

    final requeteSansEspaces = requete.replaceAll(RegExp(r'\s+'), '');

    return _patients.where((patient) {
      final nom = (patient['nom'] ?? '').toString().toLowerCase();
      final prenom = (patient['prenom'] ?? '').toString().toLowerCase();
      final telephone = (patient['telephone'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), '');
      final dossier = (patient['numero_dossier'] ?? '')
          .toString()
          .toLowerCase();
      final nomComplet = '$prenom $nom';
      final nomCompletInverse = '$nom $prenom';

      if (requeteSansEspaces.isNotEmpty &&
          telephone.contains(requeteSansEspaces)) {
        return true;
      }

      return nom.contains(requete) ||
          prenom.contains(requete) ||
          dossier.contains(requete) ||
          nomComplet.contains(requete) ||
          nomCompletInverse.contains(requete);
    }).toList();
  }

  List<Map<String, dynamic>> get _listeAffichee {
    if (_ongletActif == 'Résultats') return _resultatsFiltres;
    return _patients;
  }

  void _surChangementRecherche(String valeur) {
    setState(() {
      _requete = valeur;
      _ongletActif = valeur.trim().isEmpty ? 'Tous' : 'Résultats';
    });
  }

  void _lancerRecherche() {
    FocusScope.of(context).unfocus();
    setState(() {
      _requete = _rechercheController.text;
      _ongletActif = 'Résultats';
    });
  }

  void _afficherTous() {
    FocusScope.of(context).unfocus();
    _rechercheController.clear();
    setState(() {
      _requete = '';
      _ongletActif = 'Tous';
    });
  }

  void _selectionnerPatient(Map<String, dynamic> patient) {
    final prenom = (patient['prenom'] ?? '').toString().trim();
    final nom = (patient['nom'] ?? '').toString().trim();
    final dossier = (patient['numero_dossier'] ?? '').toString().trim();
    final nomComplet = [
      prenom,
      nom,
    ].where((element) => element.isNotEmpty).join(' ');

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.bleu,
          content: Text(
            'Patient sélectionné : '
            '${nomComplet.isEmpty ? 'Patient' : nomComplet}'
            '${dossier.isEmpty ? '' : ' ($dossier)'}',
          ),
        ),
      );
  }

  String _valeur(Object? valeur) {
    final texte = valeur?.toString().trim() ?? '';
    return texte.isEmpty || texte == 'null' ? '—' : texte;
  }

  String _dateDerniereConsultation(Object? valeur) {
    final date = DateTime.tryParse(valeur?.toString() ?? '');
    if (date == null) return 'Aucune';

    final locale = date.toLocal();
    final jour = locale.day.toString().padLeft(2, '0');
    final mois = locale.month.toString().padLeft(2, '0');
    return '$jour/$mois/${locale.year}';
  }

  @override
  Widget build(BuildContext context) {
    final liste = _listeAffichee;

    return LayoutBuilder(
      builder: (context, contraintes) {
        final compact = contraintes.maxWidth < 640;

        return SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Rechercher un patient',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.texte,
                ),
              ),
              const SizedBox(height: 20),
              _construireChampRecherche(),
              const SizedBox(height: 18),
              Row(
                children: [
                  _construireOnglet(
                    'Tous',
                    _ongletActif == 'Tous',
                    _afficherTous,
                  ),
                  const SizedBox(width: 10),
                  _construireOnglet(
                    'Résultats',
                    _ongletActif == 'Résultats',
                    () {
                      FocusScope.of(context).unfocus();
                      setState(() => _ongletActif = 'Résultats');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _construireTableau(liste),
              if (widget.peutEnregistrerPatient) ...[
                const SizedBox(height: 24),
                _construireEncadreNouveauPatient(),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _construireChampRecherche() {
    return TextField(
      controller: _rechercheController,
      textInputAction: TextInputAction.search,
      onChanged: _surChangementRecherche,
      onSubmitted: (_) => _lancerRecherche(),
      decoration: InputDecoration(
        hintText: 'Nom, N° de dossier ou téléphone',
        hintStyle: const TextStyle(
          color: AppColors.texteSecondaire,
          fontSize: 14.5,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        suffixIcon: IconButton(
          tooltip: 'Rechercher',
          onPressed: _lancerRecherche,
          icon: const Icon(Icons.search, color: AppColors.bleu),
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
          borderSide: const BorderSide(color: AppColors.bleuMoyen, width: 1.6),
        ),
      ),
    );
  }

  Widget _construireOnglet(String titre, bool actif, VoidCallback onTap) {
    return Material(
      color: actif ? AppColors.bleu : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: actif ? AppColors.bleu : const Color(0xFFCBD5E1),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Text(
            titre,
            style: TextStyle(
              color: actif ? Colors.white : AppColors.texte,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _construireTableau(List<Map<String, dynamic>> liste) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bordure),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (_chargement)
            const LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: AppColors.bleuClair,
              color: AppColors.bleuMoyen,
            ),
          if (_erreur != null)
            _construireErreur()
          else ...[
            LayoutBuilder(
              builder: (context, contraintes) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: contraintes.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(
                        const Color(0xFFF3F6FA),
                      ),
                      headingTextStyle: const TextStyle(
                        color: AppColors.bleu,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                      dataTextStyle: const TextStyle(
                        color: AppColors.texte,
                        fontSize: 13.5,
                      ),
                      horizontalMargin: 20,
                      columnSpacing: 28,
                      headingRowHeight: 48,
                      dataRowMinHeight: 54,
                      dataRowMaxHeight: 58,
                      dividerThickness: 0.8,
                      columns: const [
                        DataColumn(label: Text('Nom')),
                        DataColumn(label: Text('Prénom')),
                        DataColumn(label: Text('Téléphone')),
                        DataColumn(label: Text('N° dossier')),
                        DataColumn(label: Text('Dernière consultation')),
                        DataColumn(label: Text('Action')),
                      ],
                      rows: liste.map((patient) {
                        return DataRow(
                          cells: [
                            DataCell(Text(_valeur(patient['nom']))),
                            DataCell(Text(_valeur(patient['prenom']))),
                            DataCell(Text(_valeur(patient['telephone']))),
                            DataCell(Text(_valeur(patient['numero_dossier']))),
                            DataCell(
                              Text(
                                _dateDerniereConsultation(
                                  patient['date_derniere_consultation'],
                                ),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  OutlinedButton(
                                    onPressed: () =>
                                        _selectionnerPatient(patient),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: AppColors.bleu,
                                      side: const BorderSide(
                                        color: Color(0xFFCBD5E1),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    child: const Text('Sélectionner'),
                                  ),
                                  if (widget.peutVerifierAssurance) ...[
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: () => verifierAssurancePour(
                                        context,
                                        ActiviteService(widget.service),
                                        patient,
                                      ),
                                      child: const Text('Assurance'),
                                    ),
                                  ],
                                  if (widget.peutCreerTicket) ...[
                                    const SizedBox(width: 8),
                                    FilledButton(
                                      onPressed: () => creerTicketPour(
                                        context,
                                        ActiviteService(widget.service),
                                        patient,
                                      ),
                                      child: const Text('Ticket'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
            ),
            if (!_chargement && liste.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                child: Column(
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 40,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _requete.trim().isNotEmpty
                          ? 'Aucun patient trouvé pour « ${_requete.trim()} ».'
                          : 'Aucun patient enregistré pour le moment.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.texteSecondaire,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),

            if (!_chargement && liste.isEmpty && widget.peutEnregistrerPatient)
              _construireEncadreNouveauPatient(),
          ],
        ],
      ),
    );
  }

  Widget _construireErreur() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline,
            size: 38,
            color: AppColors.texteSecondaire,
          ),
          const SizedBox(height: 10),
          Text(
            _erreur!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.texteSecondaire),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _chargerPatients,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }

  Widget _construireEncadreNouveauPatient() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.bleuClair,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD1E3F3)),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.account_circle,
                  color: AppColors.bleu,
                  size: 32,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Aucun résultat ? ',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.bleu,
                          fontSize: 14.5,
                        ),
                      ),
                      TextSpan(
                        text: 'Cliquez sur le bouton ci-dessous pour enregistrer un nouveau patient.',
                        style: TextStyle(
                          color: AppColors.texte,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: widget.onNouveauPatient,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Nouveau patient',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.bleu,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 30),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
