import 'package:flutter/material.dart';

import '../../services/activite_service.dart';

/// US12 : fenêtre de création d'un ticket pour un patient.
Future<void> creerTicketPour(
  BuildContext context,
  ActiviteService api,
  Map<String, dynamic> patient,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _TicketDialog(api: api, patient: patient),
  );
}

class _TicketDialog extends StatefulWidget {
  final ActiviteService api;
  final Map<String, dynamic> patient;

  const _TicketDialog({required this.api, required this.patient});

  @override
  State<_TicketDialog> createState() => _TicketDialogState();
}

class _TicketDialogState extends State<_TicketDialog> {
  String service = 'CONSULTATION';
  bool envoi = false;
  String? erreur;
  Map<String, dynamic>? ticket;

  Future<void> creer() async {
    final id = int.tryParse(widget.patient['id']?.toString() ?? '');

    if (id == null) {
      setState(() => erreur = 'Patient introuvable.');
      return;
    }

    setState(() {
      envoi = true;
      erreur = null;
    });

    try {
      final resultat = await widget.api.creerTicket(id, service);

      if (!mounted) return;

      setState(() {
        ticket = resultat;
        envoi = false;
      });
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.reseau
            ? 'Pas de connexion : le ticket ne peut pas être créé pour le moment.'
            : e.message;
        envoi = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = widget.patient;
    final nomComplet = '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}';

    return AlertDialog(
      title: const Text('Créer un ticket'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              nomComplet.trim(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('Dossier ${patient['numero_dossier'] ?? ''}'),
            const SizedBox(height: 16),
            if (ticket == null) ...[
              const Text('Service'),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'CONSULTATION', label: Text('Consultation')),
                  ButtonSegment(value: 'CPN', label: Text('CPN')),
                  ButtonSegment(value: 'VACCINATION', label: Text('Vaccin')),
                ],
                selected: {service},
                onSelectionChanged: envoi
                    ? null
                    : (choix) => setState(() => service = choix.first),
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F3FC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ticket ${ticket!['numero']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${ticket!['tarif_libelle']}'),
                    Text(
                      '${ticket!['montant_applique']} FCFA',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      ticket!['statut'] == 'PAYE'
                          ? 'Aucun paiement à effectuer.'
                          : 'À payer à la caisse.',
                    ),
                  ],
                ),
              ),
            ],
            if (erreur != null) ...[
              const SizedBox(height: 12),
              Text(erreur!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: envoi ? null : () => Navigator.pop(context),
          child: Text(ticket == null ? 'Annuler' : 'Fermer'),
        ),
        if (ticket == null)
          FilledButton(
            onPressed: envoi ? null : creer,
            child: Text(envoi ? 'Création...' : 'Créer le ticket'),
          ),
      ],
    );
  }
}
