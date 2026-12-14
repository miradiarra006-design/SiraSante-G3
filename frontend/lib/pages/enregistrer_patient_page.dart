import 'package:flutter/material.dart';
import '../services/utilisateur_service.dart';

class EnregistrerPatientPage extends StatefulWidget {
  final UtilisateurService service;

  const EnregistrerPatientPage({
    super.key,
    required this.service,
  });

  @override
  State<EnregistrerPatientPage> createState() =>
      _EnregistrerPatientPageState();
}

class _EnregistrerPatientPageState
    extends State<EnregistrerPatientPage> {
  final _formKey = GlobalKey<FormState>();

  final _nomController = TextEditingController();
  final _prenomController = TextEditingController();
  final _ageController = TextEditingController();
  final _telephoneController = TextEditingController();
  final _quartierController = TextEditingController();
  final _autreContactController = TextEditingController();

  DateTime? _dateNaissance;
  String? _sexe;
  bool _chargement = false;

  static const Color vert = Color(0xFF087F5B);

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _ageController.dispose();
    _telephoneController.dispose();
    _quartierController.dispose();
    _autreContactController.dispose();
    super.dispose();
  }

  Future<void> choisirDateNaissance() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(
        const Duration(days: 365 * 20),
      ),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: 'Date de naissance',
    );

    if (date != null) {
      setState(() {
        _dateNaissance = date;
      });
    }
  }

  Future<void> enregistrerPatient() async {
    if (!_formKey.currentState!.validate()) return;

    if (_sexe == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez choisir le sexe.')),
      );
      return;
    }

    if (_dateNaissance == null && _ageController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez renseigner la date de naissance ou l’âge.'),
        ),
      );
      return;
    }

    final donnees = <String, dynamic>{
      'nom': _nomController.text.trim(),
      'prenom': _prenomController.text.trim(),
      'sexe': _sexe,
      'telephone': _telephoneController.text.trim(),
      'quartier': _quartierController.text.trim(),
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

      final numero = resultat['numero_dossier']?.toString() ?? '';

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Patient enregistré'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                color: vert,
                size: 55,
              ),
              const SizedBox(height: 15),
              const Text('L’enregistrement a réussi.'),
              const SizedBox(height: 10),
              const Text('Numéro du dossier :'),
              Text(
                numero,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: vert,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _viderFormulaire();
              },
              child: const Text('Terminer'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _chargement = false);
      }
    }
  }

  void _viderFormulaire() {
    _formKey.currentState?.reset();

    _nomController.clear();
    _prenomController.clear();
    _ageController.clear();
    _telephoneController.clear();
    _quartierController.clear();
    _autreContactController.clear();

    setState(() {
      _dateNaissance = null;
      _sexe = null;
    });
  }

  Widget champTexte({
    required String label,
    required TextEditingController controller,
    required IconData icone,
    TextInputType clavier = TextInputType.text,
    bool obligatoire = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: clavier,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icone, color: vert),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        validator: (value) {
          if (obligatoire && (value == null || value.trim().isEmpty)) {
            return 'Ce champ est obligatoire.';
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      appBar: AppBar(
        title: const Text('Enregistrer un patient'),
        backgroundColor: vert,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.person_add_alt_1,
                        size: 55,
                        color: vert,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Nouveau dossier patient',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 25),

                      champTexte(
                        label: 'Nom',
                        controller: _nomController,
                        icone: Icons.person,
                      ),

                      champTexte(
                        label: 'Prénom',
                        controller: _prenomController,
                        icone: Icons.person_outline,
                      ),

                      const Text(
                        'Date de naissance ou âge',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),

                      OutlinedButton.icon(
                        onPressed: choisirDateNaissance,
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          _dateNaissance == null
                              ? 'Choisir la date de naissance'
                              : '${_dateNaissance!.day.toString().padLeft(2, '0')}/'
                                '${_dateNaissance!.month.toString().padLeft(2, '0')}/'
                                '${_dateNaissance!.year}',
                        ),
                      ),

                      const SizedBox(height: 10),

                      champTexte(
                        label: 'Âge (si la date est inconnue)',
                        controller: _ageController,
                        icone: Icons.cake,
                        clavier: TextInputType.number,
                        obligatoire: false,
                      ),

                      DropdownButtonFormField<String>(
                        initialValue: _sexe,
                        decoration: InputDecoration(
                          labelText: 'Sexe',
                          prefixIcon: const Icon(
                            Icons.wc,
                            color: vert,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'M',
                            child: Text('Masculin'),
                          ),
                          DropdownMenuItem(
                            value: 'F',
                            child: Text('Féminin'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _sexe = value);
                        },
                      ),

                      const SizedBox(height: 16),

                      champTexte(
                        label: 'Téléphone',
                        controller: _telephoneController,
                        icone: Icons.phone,
                        clavier: TextInputType.phone,
                      ),

                      champTexte(
                        label: 'Quartier',
                        controller: _quartierController,
                        icone: Icons.location_on,
                      ),

                      champTexte(
                        label: 'Contact alternatif',
                        controller: _autreContactController,
                        icone: Icons.contact_phone,
                        clavier: TextInputType.phone,
                        obligatoire: false,
                      ),

                      const SizedBox(height: 10),

                      SizedBox(
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed:
                              _chargement ? null : enregistrerPatient,
                          icon: _chargement
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save),
                          label: Text(
                            _chargement
                                ? 'Enregistrement...'
                                : 'Enregistrer le patient',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: vert,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
