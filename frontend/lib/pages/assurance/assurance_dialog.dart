import 'package:flutter/material.dart';

import '../../services/activite_service.dart';

/// US05 : fenêtre de vérification de l'assurance d'un patient.
Future<void> verifierAssurancePour(
  BuildContext context,
  ActiviteService api,
  Map<String, dynamic> patient,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _AssuranceDialog(api: api, patient: patient),
  );
}

class _AssuranceDialog extends StatefulWidget {
  final ActiviteService api;
  final Map<String, dynamic> patient;

  const _AssuranceDialog({required this.api, required this.patient});

  @override
  State<_AssuranceDialog> createState() => _AssuranceDialogState();
}

class _AssuranceDialogState extends State<_AssuranceDialog> {
  final organisme = TextEditingController(text: 'AMO');
  final numero = TextEditingController();
  DateTime? validite;

  bool envoi = false;
  bool chargement = true;
  String statut = 'AUCUNE';
  String? erreur;

  int? get patientId =>
      int.tryParse(widget.patient['id']?.toString() ?? '');

  @override
  void initState() {
    super.initState();
    chargerStatut();
  }

  @override
  void dispose() {
    organisme.dispose();
    numero.dispose();
    super.dispose();
  }

  Future<void> chargerStatut() async {
    final id = patientId;

    if (id == null) {
      setState(() {
        erreur = 'Patient introuvable.';
        chargement = false;
      });
      return;
    }

    try {
      final resultat = await widget.api.statutAssurance(id);

      if (!mounted) return;

      setState(() {
        statut = resultat['statut']?.toString() ?? 'AUCUNE';
        chargement = false;
      });
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.reseau ? 'Pas de connexion au serveur.' : e.message;
        chargement = false;
      });
    }
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> choisirDate() async {
    final maintenant = DateTime.now();

    final choix = await showDatePicker(
      context: context,
      initialDate: validite ?? maintenant,
      firstDate: DateTime(maintenant.year - 5),
      lastDate: DateTime(maintenant.year + 10),
    );

    if (choix != null) setState(() => validite = choix);
  }

  Future<void> enregistrer() async {
    final id = patientId;

    if (id == null) {
      setState(() => erreur = 'Patient introuvable.');
      return;
    }

    setState(() {
      envoi = true;
      erreur = null;
    });

    try {
      final resultat = await widget.api.enregistrerAssurance(id, {
        'organisme': organisme.text.trim(),
        'numero_assure': numero.text.trim(),
        if (validite != null) 'date_validite': _date(validite!),
      });

      if (!mounted) return;

      setState(() {
        statut = resultat['statut']?.toString() ?? statut;
        envoi = false;
      });
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.reseau ? 'Pas de connexion au serveur.' : e.message;
        envoi = false;
      });
    }
  }

  (String, Color) get presentation {
    switch (statut) {
      case 'VALIDE':
        return ('Assurance valide', Colors.green);
      case 'EXPIREE':
        return ('Assurance expirée', Colors.orange);
      case 'INCOMPLETE':
        return ('Informations incomplètes', Colors.orange);
      case 'A_VERIFIER':
        return ('À vérifier', Colors.blueGrey);
      default:
        return ('Aucune assurance enregistrée', Colors.grey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = widget.patient;
    final (libelle, couleur) = presentation;

    return AlertDialog(
      title: const Text('Assurance du patient'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}'.trim(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Dossier ${patient['numero_dossier'] ?? ''}'),
              const SizedBox(height: 12),
              if (chargement)
                const LinearProgressIndicator()
              else
                Chip(
                  avatar: Icon(Icons.verified_user, color: couleur),
                  label: Text(libelle),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: organisme,
                decoration: const InputDecoration(labelText: 'Organisme'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: numero,
                decoration: const InputDecoration(
                  labelText: "Numéro d'assuré",
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: choisirDate,
                icon: const Icon(Icons.event),
                label: Text(
                  validite == null
                      ? 'Date de validité (facultative)'
                      : 'Valable jusqu\'au ${_date(validite!)}',
                ),
              ),
              if (erreur != null) ...[
                const SizedBox(height: 12),
                Text(erreur!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: envoi ? null : () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
        FilledButton(
          onPressed: envoi ? null : enregistrer,
          child: Text(envoi ? 'Vérification...' : 'Enregistrer et vérifier'),
        ),
      ],
    );
  }
}
