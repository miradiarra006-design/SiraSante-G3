import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/utilisateur_service.dart';
import '../widgets/app_shell.dart';
import 'connexion_page.dart';

/// Résultat renvoyé au tableau de bord lorsqu'on quitte l'enregistrement.
class ResultatEnregistrementPatient {
  final bool enregistre;
  final int? pageDemandee;

  const ResultatEnregistrementPatient({
    this.enregistre = false,
    this.pageDemandee,
  });
}

class EnregistrerPatientPage extends StatefulWidget {
  final UtilisateurService service;
  final String username;
  final String role;

  const EnregistrerPatientPage({
    super.key,
    required this.service,
    this.username = 'Utilisateur',
    this.role = "Agent d'accueil",
  });

  @override
  State<EnregistrerPatientPage> createState() =>
      _EnregistrerPatientPageState();
}

class _EnregistrerPatientPageState extends State<EnregistrerPatientPage> {
  final _formKey = GlobalKey<FormState>();

  final _nomController = TextEditingController();
  final _prenomController = TextEditingController();
  final _ageController = TextEditingController();
  final _telephoneController = TextEditingController();
  final _autreContactController = TextEditingController();

  DateTime? _dateNaissance;
  String? _sexe;
  String? _quartier;
  bool _chargement = false;
  int _generationFormulaire = 0;

  static const List<String> _quartiers = <String>[
    'Badalabougou',
    'Baco-Djicoroni',
    'Magnambougou',
    'Faladié',
    'Sogoniko',
    'Yirimadio',
    'Sabalibougou',
    'Autre',
  ];

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _ageController.dispose();
    _telephoneController.dispose();
    _autreContactController.dispose();
    super.dispose();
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

  Future<void> _choisirDateNaissance() async {
    final maintenant = DateTime.now();
    final dateInitiale = _dateNaissance ??
        DateTime(
          maintenant.year - 20,
          maintenant.month,
          maintenant.day,
        );

    final date = await showDatePicker(
      context: context,
      initialDate: dateInitiale,
      firstDate: DateTime(1900),
      lastDate: maintenant,
      helpText: 'Date de naissance',
      cancelText: 'Annuler',
      confirmText: 'Choisir',
    );

    if (date != null && mounted) {
      setState(() {
        _dateNaissance = date;
        _ageController.clear();
      });
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Future<void> _enregistrerPatient() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (_sexe == null) {
      _afficherMessage('Veuillez choisir le sexe.');
      return;
    }

    if (_quartier == null) {
      _afficherMessage('Veuillez choisir le quartier.');
      return;
    }

    if (_dateNaissance == null && _ageController.text.trim().isEmpty) {
      _afficherMessage(
        'Renseignez la date de naissance ou l’âge du patient.',
      );
      return;
    }

    final donnees = <String, dynamic>{
      'nom': _nomController.text.trim(),
      'prenom': _prenomController.text.trim(),
      'sexe': _sexe,
      'telephone': _telephoneController.text.trim(),
      'quartier': _quartier,
      'autre_contact': _autreContactController.text.trim(),
    };

    if (_dateNaissance != null) {
      donnees['date_naissance'] =
          '${_dateNaissance!.year.toString().padLeft(4, '0')}-'
          '${_dateNaissance!.month.toString().padLeft(2, '0')}-'
          '${_dateNaissance!.day.toString().padLeft(2, '0')}';
    } else {
      donnees['age'] = int.parse(_ageController.text.trim());
    }

    setState(() => _chargement = true);

    try {
      final resultat =
          await widget.service.enregistrerPatient(donnees);

      if (!mounted) return;
      setState(() => _chargement = false);

      final numero = resultat['numero_dossier']?.toString() ?? '';

      final terminer = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return PopScope(
            canPop: false,
            child: AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text('Patient enregistré'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: Color(0xFF2E9E5B),
                    size: 58,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'L’enregistrement a réussi.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Numéro du dossier :',
                    style: TextStyle(color: AppColors.texteSecondaire),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    numero.isEmpty ? '—' : numero,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.bleu,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Terminer'),
                ),
              ],
            ),
          );
        },
      );

      if (!mounted) return;

      if (terminer == true) {
        Navigator.of(context).pop(
          const ResultatEnregistrementPatient(enregistre: true),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _chargement = false);

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: const Color(0xFFC0392B),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _viderFormulaire() {
    _formKey.currentState?.reset();

    _nomController.clear();
    _prenomController.clear();
    _ageController.clear();
    _telephoneController.clear();
    _autreContactController.clear();

    setState(() {
      _dateNaissance = null;
      _sexe = null;
      _quartier = null;
      _generationFormulaire++;
    });
  }

  Future<void> _seDeconnecter() async {
    final confirme = await confirmerDeconnexion(context);
    if (!confirme || !mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ConnexionPage()),
      (route) => false,
    );
  }

  InputDecoration _decorationChamp({String? hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: AppColors.texteSecondaire,
        fontSize: 14,
      ),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 16,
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
    bool obligatoire = true,
    String? aide,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
              color: AppColors.texte,
            ),
            children: [
              if (obligatoire)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: Color(0xFFD9534F)),
                ),
            ],
          ),
        ),
        if (aide != null) ...[
          const SizedBox(height: 2),
          Text(
            aide,
            style: const TextStyle(
              color: AppColors.texteSecondaire,
              fontSize: 11.5,
            ),
          ),
        ],
        const SizedBox(height: 7),
        enfant,
      ],
    );
  }

  Widget _champTexte({
    required TextEditingController controller,
    required String hintText,
    TextInputType clavier = TextInputType.text,
    List<TextInputFormatter>? formateurs,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: clavier,
      inputFormatters: formateurs,
      onChanged: onChanged,
      validator: validator,
      style: const TextStyle(color: AppColors.texte, fontSize: 14.5),
      decoration: _decorationChamp(hintText: hintText),
    );
  }

  String? _validerObligatoire(String? valeur, String message) {
    if (valeur == null || valeur.trim().isEmpty) return message;
    return null;
  }

  String? _validerTelephone(String? valeur) {
    final texte = (valeur ?? '').trim();
    if (texte.isEmpty) return 'Le téléphone est obligatoire.';
    if (!RegExp(r'^[0-9]{8}$').hasMatch(texte)) {
      return 'Saisissez un numéro de 8 chiffres.';
    }
    return null;
  }

  String? _validerTelephoneOptionnel(String? valeur) {
    final texte = (valeur ?? '').trim();
    if (texte.isEmpty) return null;
    if (!RegExp(r'^[0-9]{8}$').hasMatch(texte)) {
      return 'Saisissez un numéro de 8 chiffres.';
    }
    return null;
  }

  String? _validerAge(String? valeur) {
    final texte = (valeur ?? '').trim();
    if (texte.isEmpty) return null;

    final age = int.tryParse(texte);
    if (age == null || age < 0 || age > 120) {
      return 'Âge invalide (0 à 120).';
    }
    return null;
  }

  Widget _champDateNaissance() {
    final texte = _dateNaissance == null
        ? 'jj/mm/aaaa'
        : _formatDate(_dateNaissance!);

    return InkWell(
      onTap: _chargement ? null : _choisirDateNaissance,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: _decorationChamp().copyWith(
          suffixIcon: _dateNaissance == null
              ? const Icon(
                  Icons.calendar_month,
                  color: AppColors.bleu,
                )
              : IconButton(
                  tooltip: 'Effacer la date',
                  onPressed: _chargement
                      ? null
                      : () => setState(() => _dateNaissance = null),
                  icon: const Icon(
                    Icons.close,
                    size: 19,
                    color: AppColors.texteSecondaire,
                  ),
                ),
        ),
        child: Text(
          texte,
          style: TextStyle(
            color: _dateNaissance == null
                ? AppColors.texteSecondaire
                : AppColors.texte,
            fontSize: 14.5,
          ),
        ),
      ),
    );
  }

  Widget _champSexe() {
    return DropdownButtonFormField<String>(
      key: ValueKey('sexe-$_generationFormulaire'),
      initialValue: _sexe,
      isExpanded: true,
      style: const TextStyle(color: AppColors.texte, fontSize: 14.5),
      hint: const Text(
        'Sélectionner',
        style: TextStyle(color: AppColors.texteSecondaire, fontSize: 14),
      ),
      decoration: _decorationChamp(),
      items: const [
        DropdownMenuItem(value: 'M', child: Text('Masculin')),
        DropdownMenuItem(value: 'F', child: Text('Féminin')),
      ],
      onChanged: _chargement
          ? null
          : (value) => setState(() => _sexe = value),
    );
  }

  Widget _champQuartier() {
    return DropdownButtonFormField<String>(
      key: ValueKey('quartier-$_generationFormulaire'),
      initialValue: _quartier,
      isExpanded: true,
      style: const TextStyle(color: AppColors.texte, fontSize: 14.5),
      hint: const Text(
        'Sélectionner',
        style: TextStyle(color: AppColors.texteSecondaire, fontSize: 14),
      ),
      decoration: _decorationChamp(),
      items: _quartiers
          .map(
            (quartier) => DropdownMenuItem<String>(
              value: quartier,
              child: Text(quartier),
            ),
          )
          .toList(),
      onChanged: _chargement
          ? null
          : (value) => setState(() => _quartier = value),
    );
  }

  Widget _construireContenu() {
    return LayoutBuilder(
      builder: (context, contraintes) {
        final compact = contraintes.maxWidth < 640;
        final deuxColonnes = contraintes.maxWidth >= 760;
        final largeurChamp = deuxColonnes
            ? (contraintes.maxWidth - 36 - 18) / 2
            : contraintes.maxWidth - 36;

        return SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Nouveau patient',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.texte,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Retour'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.bleu,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Renseignez les informations du patient pour générer son dossier.',
                style: TextStyle(
                  color: AppColors.texteSecondaire,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.bordure),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
                        child: Text(
                          'Informations personnelles',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.bleu,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Wrap(
                          spacing: 18,
                          runSpacing: 18,
                          children: [
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Nom',
                                enfant: _champTexte(
                                  controller: _nomController,
                                  hintText: 'Nom du patient',
                                  validator: (value) =>
                                      _validerObligatoire(
                                    value,
                                    'Le nom est obligatoire.',
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Prénom',
                                enfant: _champTexte(
                                  controller: _prenomController,
                                  hintText: 'Prénom du patient',
                                  validator: (value) =>
                                      _validerObligatoire(
                                    value,
                                    'Le prénom est obligatoire.',
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Date de naissance',
                                obligatoire: false,
                                aide:
                                    'Laissez vide si seul l’âge est connu.',
                                enfant: _champDateNaissance(),
                              ),
                            ),
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Sexe',
                                enfant: _champSexe(),
                              ),
                            ),
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Quartier',
                                enfant: _champQuartier(),
                              ),
                            ),
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Téléphone',
                                enfant: _champTexte(
                                  controller: _telephoneController,
                                  hintText: '8 chiffres',
                                  clavier: TextInputType.phone,
                                  formateurs: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(8),
                                  ],
                                  validator: _validerTelephone,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Contact alternatif',
                                obligatoire: false,
                                enfant: _champTexte(
                                  controller: _autreContactController,
                                  hintText: 'Autre numéro (optionnel)',
                                  clavier: TextInputType.phone,
                                  formateurs: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(8),
                                  ],
                                  validator: _validerTelephoneOptionnel,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: largeurChamp,
                              child: _champAvecLabel(
                                label: 'Âge',
                                obligatoire: false,
                                aide:
                                    'En années, si la date de naissance est inconnue.',
                                enfant: _champTexte(
                                  controller: _ageController,
                                  hintText: 'Ex. : 32',
                                  clavier: TextInputType.number,
                                  formateurs: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(3),
                                  ],
                                  validator: _validerAge,
                                  onChanged: (value) {
                                    if (value.trim().isNotEmpty &&
                                        _dateNaissance != null) {
                                      setState(() => _dateNaissance = null);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.all(18),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: AppColors.bleuClair,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info,
                              color: AppColors.bleu,
                              size: 24,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Le numéro de dossier sera généré '
                                'automatiquement après l’enregistrement.',
                                style: TextStyle(
                                  color: AppColors.bleuFonce,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.bordure),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Wrap(
                          spacing: 15,
                          runSpacing: 10,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            OutlinedButton(
                              onPressed: _chargement
                                  ? null
                                  : _viderFormulaire,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(160, 46),
                                foregroundColor: AppColors.texte,
                                side: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                              ),
                              child: const Text('Annuler'),
                            ),
                            ElevatedButton.icon(
                              onPressed: _chargement
                                  ? null
                                  : _enregistrerPatient,
                              icon: _chargement
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save),
                              label: Text(
                                _chargement
                                    ? 'Enregistrement...'
                                    : 'Enregistrer',
                              ),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(170, 46),
                                backgroundColor: AppColors.bleu,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      username: widget.username,
      role: widget.role,
      items: menuPourRole(widget.role),
      activeIndex: 1,
      breadcrumb: "Enregistrement d'un patient",
      onMenuSelected: (index) {
        Navigator.of(context).pop(
          ResultatEnregistrementPatient(pageDemandee: index),
        );
      },
      onDeconnexion: () {
        _seDeconnecter();
      },
      child: _construireContenu(),
    );
  }
}
