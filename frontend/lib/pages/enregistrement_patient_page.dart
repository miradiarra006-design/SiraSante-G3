import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/utilisateur_service.dart';

class EnregistrementPatientPage extends StatefulWidget {
  final UtilisateurService service;

  const EnregistrementPatientPage({
    super.key,
    required this.service,
  });

  @override
  State<EnregistrementPatientPage> createState() =>
      _EnregistrementPatientPageState();
}

class _EnregistrementPatientPageState
    extends State<EnregistrementPatientPage> {
  final _formKey = GlobalKey<FormState>();

  final _nomController = TextEditingController();
  final _prenomController = TextEditingController();
  final _ageController = TextEditingController();
  final _telephoneController = TextEditingController();
  final _quartierController = TextEditingController();
  final _autreContactController = TextEditingController();

  static const Color bleu = Color(0xFF123B68);

  String? sexe;
  DateTime? dateNaissance;

  bool utiliserAge = false;
  bool chargement = false;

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
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: 'Date de naissance',
    );

    if (date != null) {
      setState(() {
        dateNaissance = date;
      });
    }
  }

  Future<void> enregistrerPatient() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (sexe == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez sélectionner le sexe.'),
        ),
      );
      return;
    }

    if (!utiliserAge && dateNaissance == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Veuillez renseigner la date de naissance ou l’âge.',
          ),
        ),
      );
      return;
    }

    setState(() {
      chargement = true;
    });

    final donnees = <String, dynamic>{
      'nom': _nomController.text.trim(),
      'prenom': _prenomController.text.trim(),
      'sexe': sexe,
      'telephone': _telephoneController.text.trim(),
      'quartier': _quartierController.text.trim(),
      'autre_contact': _autreContactController.text.trim(),
      'date_naissance': utiliserAge
          ? null
          : '${dateNaissance!.year.toString().padLeft(4, '0')}-'
              '${dateNaissance!.month.toString().padLeft(2, '0')}-'
              '${dateNaissance!.day.toString().padLeft(2, '0')}',
      'age': utiliserAge
          ? int.tryParse(_ageController.text.trim())
          : null,
    };

    try {
      final resultat =
          await widget.service.enregistrerPatient(donnees);

      if (!mounted) return;

      final numeroDossier = resultat['numero_dossier'] ?? '';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Patient enregistré. Dossier : $numeroDossier',
          ),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true);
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
        setState(() {
          chargement = false;
        });
      }
    }
  }

  Widget champTexte({
    required String label,
    required TextEditingController controller,
    TextInputType type = TextInputType.text,
    String? Function(String?)? validator,
    List<TextInputFormatter>? formatters,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: type,
      inputFormatters: formatters,
      validator: validator ??
          (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Ce champ est obligatoire.';
            }
            return null;
          },
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(
        title: const Text('Enregistrer un patient'),
        backgroundColor: bleu,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Informations du patient',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: bleu,
                        ),
                      ),

                      const SizedBox(height: 25),

                      champTexte(
                        label: 'Nom',
                        controller: _nomController,
                      ),

                      const SizedBox(height: 16),

                      champTexte(
                        label: 'Prénom',
                        controller: _prenomController,
                      ),

                      const SizedBox(height: 16),

                      DropdownButtonFormField<String>(
                        initialValue: sexe,
                        decoration: const InputDecoration(
                          labelText: 'Sexe',
                          border: OutlineInputBorder(),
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
                          setState(() {
                            sexe = value;
                          });
                        },
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'Date de naissance ou âge',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Je connais uniquement son âge',
                        ),
                        value: utiliserAge,
                        onChanged: (value) {
                          setState(() {
                            utiliserAge = value;
                            dateNaissance = null;
                            _ageController.clear();
                          });
                        },
                      ),

                      if (utiliserAge)
                        champTexte(
                          label: 'Âge en années',
                          controller: _ageController,
                          type: TextInputType.number,
                          formatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validator: (value) {
                            final age = int.tryParse(value ?? '');

                            if (age == null || age < 0 || age > 120) {
                              return 'Veuillez saisir un âge valide.';
                            }
                            return null;
                          },
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: choisirDateNaissance,
                          icon: const Icon(Icons.calendar_month),
                          label: Text(
                            dateNaissance == null
                                ? 'Choisir la date de naissance'
                                : '${dateNaissance!.day}/'
                                    '${dateNaissance!.month}/'
                                    '${dateNaissance!.year}',
                          ),
                        ),

                      const SizedBox(height: 20),

                      champTexte(
                        label: 'Téléphone principal',
                        controller: _telephoneController,
                        type: TextInputType.phone,
                        formatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          if (value == null ||
                              !RegExp(r'^\d{8}$').hasMatch(value)) {
                            return 'Le numéro doit contenir 8 chiffres.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      champTexte(
                        label: 'Quartier',
                        controller: _quartierController,
                      ),

                      const SizedBox(height: 16),

                      champTexte(
                        label: 'Autre numéro de contact',
                        controller: _autreContactController,
                        type: TextInputType.phone,
                        formatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          if (value == null ||
                              !RegExp(r'^\d{8}$').hasMatch(value)) {
                            return 'Veuillez saisir un numéro de 8 chiffres.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 30),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed:
                              chargement ? null : enregistrerPatient,
                          icon: chargement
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
                            chargement
                                ? 'Enregistrement...'
                                : 'Enregistrer le patient',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: bleu,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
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