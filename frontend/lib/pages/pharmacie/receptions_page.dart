import 'package:flutter/material.dart';

import '../../services/pharmacie_service.dart';
import '../../services/utilisateur_service.dart';

class _LotSaisie {
  final numeroController = TextEditingController();
  final quantiteController = TextEditingController();

  DateTime? datePeremption;

  void dispose() {
    numeroController.dispose();
    quantiteController.dispose();
  }
}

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
        final id = int.tryParse(
          ligne['ligne_commande'].toString(),
        );

        if (id == ligneId) {
          total += int.tryParse(
                ligne['quantite_recue'].toString(),
              ) ??
              0;
        }
      }
    }

    return total;
  }

  String formaterDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String datePourApi(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> choisirDate(
    BuildContext context,
    _LotSaisie lot,
    StateSetter actualiser,
  ) async {
    final maintenant = DateTime.now();

    final aujourdHui = DateTime(
      maintenant.year,
      maintenant.month,
      maintenant.day,
    );

    final date = await showDatePicker(
      context: context,
      initialDate: lot.datePeremption ?? aujourdHui,
      firstDate: aujourdHui,
      lastDate: DateTime(2100),
      helpText: 'Date de péremption',
      cancelText: 'Annuler',
      confirmText: 'Choisir',
    );

    if (date != null) {
      actualiser(() {
        lot.datePeremption = date;
      });
    }
  }

  String? validerLots(
    Map<int, List<_LotSaisie>> lotsParLigne,
    Map<int, int> restes,
  ) {
    bool auMoinsUnLot = false;

    for (final entree in lotsParLigne.entries) {
      final ligneId = entree.key;
      final lots = entree.value;

      int total = 0;
      final numeros = <String>{};

      for (final lot in lots) {
        final numero = lot.numeroController.text.trim();
        final quantiteTexte = lot.quantiteController.text.trim();

        final ligneCommencee =
            numero.isNotEmpty ||
            quantiteTexte.isNotEmpty ||
            lot.datePeremption != null;

        if (!ligneCommencee) {
          continue;
        }

        auMoinsUnLot = true;

        if (numero.isEmpty) {
          return 'Saisissez le numéro de chaque lot.';
        }

        if (lot.datePeremption == null) {
          return 'Choisissez la date de péremption de chaque lot.';
        }

        final quantite = int.tryParse(quantiteTexte);

        if (quantite == null || quantite <= 0) {
          return 'Chaque quantité doit être un entier supérieur à zéro.';
        }

        if (!numeros.add(numero)) {
          return 'Un même numéro de lot ne peut apparaître deux fois sur une ligne.';
        }

        total += quantite;
      }

      if (total > 0 && total > (restes[ligneId] ?? 0)) {
        return 'La quantité totale des lots dépasse la quantité restante à recevoir.';
      }
    }

    if (!auMoinsUnLot) {
      return 'Saisissez au moins un lot à réceptionner.';
    }

    return null;
  }

  Future<void> enregistrerReception(dynamic commande) async {
    final lignesCommande =
        commande['lignes'] as List<dynamic>? ?? [];

    final observationController = TextEditingController();

    final lotsParLigne = <int, List<_LotSaisie>>{};
    final restes = <int, int>{};

    for (final ligne in lignesCommande) {
      final id = int.parse(ligne['id'].toString());

      final commandee =
          int.tryParse(ligne['quantite'].toString()) ?? 0;

      final dejaRecue = quantiteDejaRecue(id);

      restes[id] = commandee - dejaRecue;
      lotsParLigne[id] = [];
    }

    try {
      final confirme = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (ctx, actualiser) {
              return AlertDialog(
                title: Text('Réception ${commande['numero']}'),
                content: SizedBox(
                  width: 600,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ...lignesCommande.map((ligne) {
                          final id = int.parse(
                            ligne['id'].toString(),
                          );

                          final commandee =
                              int.tryParse(
                                ligne['quantite'].toString(),
                              ) ??
                              0;

                          final dejaRecue =
                              quantiteDejaRecue(id);

                          final reste = restes[id] ?? 0;

                          final lots = lotsParLigne[id]!;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ligne['medicament_nom'] ??
                                        'Médicament',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),

                                  const SizedBox(height: 8),

                                  Text(
                                    'Quantité commandée : $commandee',
                                  ),

                                  Text(
                                    'Quantité déjà reçue : $dejaRecue',
                                  ),

                                  Text(
                                    'Reste à recevoir : $reste',
                                    style: const TextStyle(
                                      color: bleu,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),

                                  const Divider(height: 24),

                                  if (reste > 0) ...[
                                    const Text(
                                      'Lots reçus',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),

                                    const SizedBox(height: 10),

                                    ...List.generate(lots.length, (index) {
                                      final lot = lots[index];

                                      return Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF4F6FA),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  'Lot ${index + 1}',
                                                  style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.bold,
                                                  ),
                                                ),
                                                const Spacer(),
                                                IconButton(
                                                  tooltip: 'Supprimer ce lot',
                                                  onPressed: () {
                                                    actualiser(() {
                                                      lots.removeAt(index);
                                                    });

                                                    lot.dispose();
                                                  },
                                                  icon: const Icon(
                                                    Icons.delete_outline,
                                                    color: Colors.red,
                                                  ),
                                                ),
                                              ],
                                            ),

                                            TextField(
                                              controller:
                                                  lot.numeroController,
                                              decoration:
                                                  const InputDecoration(
                                                labelText: 'Numéro de lot',
                                                border:
                                                    OutlineInputBorder(),
                                                prefixIcon: Icon(
                                                  Icons.qr_code,
                                                ),
                                              ),
                                            ),

                                            const SizedBox(height: 10),

                                            InkWell(
                                              onTap: () => choisirDate(
                                                ctx,
                                                lot,
                                                actualiser,
                                              ),
                                              child: InputDecorator(
                                                decoration:
                                                    const InputDecoration(
                                                  labelText:
                                                      'Date de péremption',
                                                  border:
                                                      OutlineInputBorder(),
                                                  prefixIcon: Icon(
                                                    Icons.calendar_month,
                                                  ),
                                                ),
                                                child: Text(
                                                  lot.datePeremption == null
                                                      ? 'Choisir une date'
                                                      : formaterDate(
                                                          lot.datePeremption!,
                                                        ),
                                                ),
                                              ),
                                            ),

                                            const SizedBox(height: 10),

                                            TextField(
                                              controller:
                                                  lot.quantiteController,
                                              keyboardType:
                                                  TextInputType.number,
                                              decoration:
                                                  const InputDecoration(
                                                labelText:
                                                    'Quantité reçue',
                                                border:
                                                    OutlineInputBorder(),
                                                prefixIcon: Icon(
                                                  Icons.inventory,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),

                                    OutlinedButton.icon(
                                      onPressed: () {
                                        actualiser(() {
                                          lots.add(_LotSaisie());
                                        });
                                      },
                                      icon: const Icon(Icons.add),
                                      label: const Text('Ajouter un lot'),
                                    ),
                                  ] else
                                    const Text(
                                      'Cette ligne est entièrement réceptionnée.',
                                      style: TextStyle(
                                        color: Colors.green,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),

                        const SizedBox(height: 8),

                        TextField(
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
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx, false);
                    },
                    child: const Text('Annuler'),
                  ),

                  FilledButton(
                    onPressed: () {
                      final message = validerLots(
                        lotsParLigne,
                        restes,
                      );

                      if (message != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(message),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }

                      Navigator.pop(ctx, true);
                    },
                    child: const Text('Enregistrer'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (confirme != true) return;

      final lignesRecues = <Map<String, dynamic>>[];

      for (final ligne in lignesCommande) {
        final id = int.parse(ligne['id'].toString());

        final lots = lotsParLigne[id]!;

        final lotsRecus = <Map<String, dynamic>>[];

        for (final lot in lots) {
          final numero = lot.numeroController.text.trim();
          final quantite =
              int.tryParse(lot.quantiteController.text.trim()) ?? 0;

          if (numero.isEmpty ||
              quantite <= 0 ||
              lot.datePeremption == null) {
            continue;
          }

          lotsRecus.add({
            'numero_lot': numero,
            'date_peremption': datePourApi(
              lot.datePeremption!,
            ),
            'quantite_recue': quantite,
          });
        }

        if (lotsRecus.isNotEmpty) {
          lignesRecues.add({
            'ligne_commande': id,
            'lots': lotsRecus,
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
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      for (final lots in lotsParLigne.values) {
        for (final lot in lots) {
          lot.dispose();
        }
      }

      observationController.dispose();
    }
  }

  String formaterDateCommande(String? valeur) {
    if (valeur == null || valeur.isEmpty) return '';

    final date = DateTime.tryParse(valeur);

    if (date == null) return valeur;

    return formaterDate(date);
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
                                'Date : ${formaterDateCommande(commande['date_commande']?.toString())}\n'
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
                                      quantiteDejaRecue(
                                    int.parse(ligne['id'].toString()),
                                  );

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