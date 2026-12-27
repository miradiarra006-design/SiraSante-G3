import 'package:flutter/material.dart';

import '../../services/pharmacie_service.dart';
import '../../services/utilisateur_service.dart';

class ReceptionsPage extends StatefulWidget {
  final UtilisateurService service;

  const ReceptionsPage({
    super.key,
    required this.service,
  });

  @override
  State<ReceptionsPage> createState() => _ReceptionsPageState();
}

class _ReceptionsPageState extends State<ReceptionsPage> {
  static const Color bleu = Color(0xFF123B68);

  late final PharmacieService api = PharmacieService(widget.service);

  bool chargement = false;
  String? erreur;

  List<dynamic> commandes = [];
  List<dynamic> receptions = [];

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
      final resultats = await Future.wait([
        api.obtenirCommandes(),
        api.obtenirReceptions(),
      ]);

      if (!mounted) return;

      setState(() {
        commandes = resultats[0];
        receptions = resultats[1];
        chargement = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.toString();
        chargement = false;
      });
    }
  }

  int quantiteDejaRecue(int ligneId) {
    int total = 0;

    for (final reception in receptions) {
      final lignes = reception['lignes'] as List<dynamic>? ?? [];

      for (final ligne in lignes) {
        if (ligne['ligne_commande'] == ligneId) {
          total += int.tryParse(
                ligne['quantite_recue'].toString(),
              ) ??
              0;
        }
      }
    }

    return total;
  }

  Future<void> enregistrerReception(dynamic commande) async {
    final lignesCommande =
        commande['lignes'] as List<dynamic>? ?? [];

    final formulaire = GlobalKey<FormState>();
    final observationController = TextEditingController();

    final quantites = <int, TextEditingController>{};

    for (final ligne in lignesCommande) {
      final id = ligne['id'] as int;
      quantites[id] = TextEditingController();
    }

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Réception ${commande['numero']}'),
        content: SizedBox(
          width: 550,
          child: SingleChildScrollView(
            child: Form(
              key: formulaire,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...lignesCommande.map((ligne) {
                    final id = ligne['id'] as int;
                    final commandee =
                        int.tryParse(ligne['quantite'].toString()) ?? 0;

                    final dejaRecue = quantiteDejaRecue(id);
                    final reste = commandee - dejaRecue;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ligne['medicament_nom'] ?? 'Médicament',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('Quantité commandée : $commandee'),
                            Text('Quantité déjà reçue : $dejaRecue'),
                            Text(
                              'Reste à recevoir : $reste',
                              style: const TextStyle(
                                color: bleu,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (reste > 0)
                              TextFormField(
                                controller: quantites[id],
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Quantité reçue maintenant',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return null;
                                  }

                                  final q = int.tryParse(value);

                                  if (q == null || q <= 0) {
                                    return 'Quantité invalide';
                                  }

                                  if (q > reste) {
                                    return 'Maximum autorisé : $reste';
                                  }

                                  return null;
                                },
                              )
                            else
                              const Text(
                                'Cette ligne est entièrement réceptionnée.',
                                style: TextStyle(color: Colors.green),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                  TextFormField(
                    controller: observationController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Observation (facultatif)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (!formulaire.currentState!.validate()) return;

              final auMoinsUneQuantite = quantites.values.any(
                (controller) =>
                    (int.tryParse(controller.text) ?? 0) > 0,
              );

              if (!auMoinsUneQuantite) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Saisissez au moins une quantité reçue.',
                    ),
                  ),
                );
                return;
              }

              Navigator.pop(ctx, true);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (confirme == true) {
      try {
        final lignesRecues = <Map<String, dynamic>>[];

        for (final ligne in lignesCommande) {
          final id = ligne['id'] as int;
          final quantite =
              int.tryParse(quantites[id]!.text) ?? 0;

          if (quantite > 0) {
            lignesRecues.add({
              'ligne_commande': id,
              'quantite_recue': quantite,
            });
          }
        }

        await api.enregistrerReception({
          'commande': commande['id'],
          'observation': observationController.text.trim(),
          'lignes': lignesRecues,
        });

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Réception enregistrée avec succès.'),
            backgroundColor: Colors.green,
          ),
        );

        await charger();
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }

    for (final controller in quantites.values) {
      controller.dispose();
    }

    observationController.dispose();
  }

  String formaterDate(String? valeur) {
    if (valeur == null || valeur.isEmpty) return '';

    final date = DateTime.tryParse(valeur);

    if (date == null) return valeur;

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final commandesARecevoir = commandes.where((commande) {
      return commande['statut'] != 'RECUE' &&
          commande['statut'] != 'ANNULEE';
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Réception des commandes'),
        backgroundColor: bleu,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: charger,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
          ),
        ],
      ),
      body: chargement
          ? const Center(child: CircularProgressIndicator())
          : erreur != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(erreur!),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: charger,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                )
              : commandesARecevoir.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucune commande à réceptionner.',
                        style: TextStyle(fontSize: 16),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: charger,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: commandesARecevoir.length,
                        itemBuilder: (context, index) {
                          final commande = commandesARecevoir[index];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ExpansionTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE5EDF6),
                                child: Icon(
                                  Icons.inventory_2,
                                  color: bleu,
                                ),
                              ),
                              title: Text(
                                commande['numero'] ?? 'Commande',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'Fournisseur : ${commande['fournisseur_nom'] ?? ''}\n'
                                'Date : ${formaterDate(commande['date_commande']?.toString())}\n'
                                'Statut : ${commande['statut'] ?? ''}',
                              ),
                              children: [
                                ...(commande['lignes'] as List<dynamic>? ?? [])
                                    .map((ligne) {
                                  final commandee =
                                      int.tryParse(
                                        ligne['quantite'].toString(),
                                      ) ??
                                      0;

                                  final dejaRecue =
                                      quantiteDejaRecue(ligne['id'] as int);

                                  return ListTile(
                                    title: Text(
                                      ligne['medicament_nom'] ??
                                          'Médicament',
                                    ),
                                    subtitle: Text(
                                      'Commandée : $commandee | '
                                      'Déjà reçue : $dejaRecue | '
                                      'Reste : ${commandee - dejaRecue}',
                                    ),
                                  );
                                }),
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      onPressed: () =>
                                          enregistrerReception(commande),
                                      icon: const Icon(Icons.add_box),
                                      label: const Text(
                                        'Enregistrer une réception',
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: bleu,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}