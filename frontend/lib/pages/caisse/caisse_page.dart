import 'package:flutter/material.dart';

import '../../services/activite_service.dart';
import '../../services/utilisateur_service.dart';

/// US13 : module Caisse. Liste les tickets et permet d'encaisser, en
/// espèces, ceux qui attendent un paiement.
class CaissePage extends StatefulWidget {
  final UtilisateurService service;

  const CaissePage({super.key, required this.service});

  @override
  State<CaissePage> createState() => _CaissePageState();
}

class _CaissePageState extends State<CaissePage> {
  static const Color bleu = Color(0xFF123B68);

  late final ActiviteService api = ActiviteService(widget.service);

  String filtre = 'EN_ATTENTE';
  bool chargement = false;
  String? erreur;
  List<Map<String, dynamic>> tickets = [];

  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final liste = await api.listerTickets(statut: filtre);

      if (!mounted) return;

      setState(() {
        tickets = liste;
        chargement = false;
      });
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.reseau
            ? 'Pas de connexion au serveur. Les tickets ne peuvent pas être chargés.'
            : e.message;
        chargement = false;
      });
    }
  }

  Future<void> encaisser(Map<String, dynamic> ticket) async {
    final montant = ticket['montant_applique'] as int? ?? 0;

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Encaisser en espèces'),
        content: Text(
          'Ticket ${ticket['numero']}\n'
          '${ticket['patient_nom']}\n\n'
          'Montant à recevoir : $montant FCFA',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Montant reçu'),
          ),
        ],
      ),
    );

    if (confirme != true) return;

    try {
      await api.payerTicket(ticket['id'] as int, montant);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ticket ${ticket['numero']} payé.')),
      );

      await charger();
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.reseau ? 'Pas de connexion : paiement non enregistré.' : e.message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Caisse',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: bleu,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Actualiser',
                onPressed: chargement ? null : charger,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'EN_ATTENTE', label: Text('En attente')),
              ButtonSegment(value: 'PAYE', label: Text('Payés')),
            ],
            selected: {filtre},
            onSelectionChanged: (choix) {
              setState(() => filtre = choix.first);
              charger();
            },
          ),
          const SizedBox(height: 16),
          if (chargement) const LinearProgressIndicator(),
          if (erreur != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(erreur!, style: const TextStyle(color: Colors.red)),
            ),
          if (!chargement && erreur == null && tickets.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Text('Aucun ticket.'),
            ),
          Expanded(
            child: ListView.separated(
              itemCount: tickets.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final ticket = tickets[index];
                final attente = ticket['statut'] == 'EN_ATTENTE';

                return Card(
                  child: ListTile(
                    title: Text(
                      '${ticket['numero']} · ${ticket['patient_nom']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${ticket['tarif_libelle']} · '
                      '${ticket['montant_applique']} FCFA',
                    ),
                    trailing: attente
                        ? FilledButton(
                            onPressed: () => encaisser(ticket),
                            child: const Text('Encaisser'),
                          )
                        : const Chip(label: Text('Payé')),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
