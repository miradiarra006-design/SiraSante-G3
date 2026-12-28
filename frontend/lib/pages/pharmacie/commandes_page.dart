import 'package:flutter/material.dart';

import '../../services/pharmacie_service.dart';
import '../../services/utilisateur_service.dart';

class CommandesPage extends StatefulWidget {
  final UtilisateurService service;

  const CommandesPage({
    super.key,
    required this.service,
  });

  @override
  State<CommandesPage> createState() => _CommandesPageState();
}

class _CommandesPageState extends State<CommandesPage> {
  static const Color bleu = Color(0xFF123B68);

  late final PharmacieService api = PharmacieService(widget.service);

  bool chargement = false;
  String? erreur;

  List<dynamic> commandes = [];
  List<dynamic> fournisseurs = [];
  List<dynamic> medicaments = [];

  @override
  void initState() {
    super.initState();
    charger();
  }

  // CHARGER LES DONNÉES
  Future<void> charger() async {
    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final resultats = await Future.wait([
        api.obtenirCommandes(),
        api.obtenirFournisseurs(),
        api.obtenirMedicaments(),
      ]);

      if (!mounted) return;

      setState(() {
        commandes = resultats[0];
        fournisseurs = resultats[1];
        medicaments = resultats[2];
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

  // CRÉER UNE NOUVELLE COMMANDE
  Future<void> ajouterCommande() async {
    if (fournisseurs.isEmpty || medicaments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ajoutez d’abord un fournisseur et un médicament.',
          ),
        ),
      );
      return;
    }

    final formulaire = GlobalKey<FormState>();

    int? fournisseurId;
    DateTime dateCommande = DateTime.now();

    final lignes = <Map<String, dynamic>>[];

    void ajouterLigne() {
      lignes.add({
        'medicament': null,
        'quantite': TextEditingController(),
        'prix': TextEditingController(),
      });
    }

    ajouterLigne();

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, actualiser) => AlertDialog(
          title: const Text('Nouvelle commande'),
          content: SizedBox(
            width: 550,
            child: SingleChildScrollView(
              child: Form(
                key: formulaire,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: fournisseurId,
                      decoration: const InputDecoration(
                        labelText: 'Fournisseur',
                        border: OutlineInputBorder(),
                      ),
                      items: fournisseurs.map((f) {
                        return DropdownMenuItem<int>(
                          value: f['id'] as int,
                          child: Text(f['nom'].toString()),
                        );
                      }).toList(),
                      onChanged: (v) {
                        actualiser(() => fournisseurId = v);
                      },
                      validator: (v) =>
                          v == null ? 'Sélectionnez un fournisseur' : null,
                    ),

                    const SizedBox(height: 16),

                    OutlinedButton.icon(
                      onPressed: () async {
                        final date = await showDatePicker(
                          context: ctx,
                          initialDate: dateCommande,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );

                        if (date != null) {
                          actualiser(() => dateCommande = date);
                        }
                      },
                      icon: const Icon(Icons.calendar_month),
                      label: Text(
                        'Date : ${dateCommande.day.toString().padLeft(2, '0')}/'
                        '${dateCommande.month.toString().padLeft(2, '0')}/'
                        '${dateCommande.year}',
                      ),
                    ),

                    const Divider(height: 30),

                    const Text(
                      'Médicaments commandés',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),

                    const SizedBox(height: 10),

                    ...List.generate(lignes.length, (index) {
                      final ligne = lignes[index];

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            children: [
                              DropdownButtonFormField<int>(
                                initialValue: ligne['medicament'] as int?,
                                decoration: const InputDecoration(
                                  labelText: 'Médicament',
                                  border: OutlineInputBorder(),
                                ),
                                items: medicaments.map((m) {
                                  return DropdownMenuItem<int>(
                                    value: m['id'] as int,
                                    child: Text(
                                      '${m['nom']} ${m['dosage'] ?? ''}',
                                    ),
                                  );
                                }).toList(),
                                onChanged: (v) {
                                  actualiser(() {
                                    ligne['medicament'] = v;
                                  });
                                },
                                validator: (v) => v == null
                                    ? 'Sélectionnez un médicament'
                                    : null,
                              ),

                              const SizedBox(height: 10),

                              TextFormField(
                                controller: ligne['quantite'],
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Quantité',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) {
                                  final q = int.tryParse(v ?? '');

                                  if (q == null || q <= 0) {
                                    return 'Quantité invalide';
                                  }

                                  return null;
                                },
                              ),

                              const SizedBox(height: 10),

                              TextFormField(
                                controller: ligne['prix'],
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Prix unitaire (FCFA)',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) {
                                  final prix = int.tryParse(v ?? '');

                                  if (prix == null || prix < 0) {
                                    return 'Prix invalide';
                                  }

                                  return null;
                                },
                              ),

                              if (lignes.length > 1)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      actualiser(() {
                                        final ligneSupprimee =
                                            lignes.removeAt(index);

                                        (ligneSupprimee['quantite']
                                                as TextEditingController)
                                            .dispose();

                                        (ligneSupprimee['prix']
                                                as TextEditingController)
                                            .dispose();
                                      });
                                    },
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                    label: const Text('Supprimer'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),

                    OutlinedButton.icon(
                      onPressed: () {
                        actualiser(ajouterLigne);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Ajouter un médicament'),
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
                if (formulaire.currentState!.validate()) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    if (confirme == true) {
      try {
        final donnees = {
          'fournisseur': fournisseurId,
          'date_commande':
              '${dateCommande.year}-'
              '${dateCommande.month.toString().padLeft(2, '0')}-'
              '${dateCommande.day.toString().padLeft(2, '0')}',
          'lignes': lignes.map((ligne) {
            return {
              'medicament': ligne['medicament'],
              'quantite': int.parse(
                (ligne['quantite'] as TextEditingController).text,
              ),
              'prix_unitaire': int.parse(
                (ligne['prix'] as TextEditingController).text,
              ),
            };
          }).toList(),
        };

        await api.creerCommande(donnees);

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Commande enregistrée avec succès.'),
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
      }
    }

    // Libérer les contrôleurs
    for (final ligne in lignes) {
      (ligne['quantite'] as TextEditingController).dispose();
      (ligne['prix'] as TextEditingController).dispose();
    }
  }

  // VALIDER ET ENVOYER UNE COMMANDE
  Future<void> validerCommande(Map<String, dynamic> commande) async {
    final commandeId = int.tryParse('${commande['id']}');

    if (commandeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Identifiant de commande invalide.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final numero = commande['numero']?.toString() ?? '';

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Valider la commande'),
        content: Text(
          'Voulez-vous valider et envoyer la commande $numero au fournisseur ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Valider et envoyer'),
          ),
        ],
      ),
    );

    if (confirme != true) return;

    try {
      await api.validerCommande(commandeId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Commande validée et envoyée avec succès.'),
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
    }
  }

  // FORMATER UNE DATE
  String formaterDate(String? valeur) {
    if (valeur == null || valeur.isEmpty) return '';

    final date = DateTime.tryParse(valeur);

    if (date == null) return valeur;

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  // INTERFACE
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),

      appBar: AppBar(
        title: const Text('Commandes de médicaments'),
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

      floatingActionButton: FloatingActionButton.extended(
        onPressed: ajouterCommande,
        backgroundColor: bleu,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle commande'),
      ),

      body: chargement
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : erreur != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 45,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          erreur!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: charger,
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                )
              : commandes.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucune commande enregistrée.',
                        style: TextStyle(fontSize: 16),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: charger,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: commandes.length,
                        itemBuilder: (context, index) {
                          final commande = commandes[index];

                          final lignes =
                              commande['lignes'] as List<dynamic>? ?? [];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ExpansionTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE5EDF6),
                                child: Icon(
                                  Icons.shopping_cart,
                                  color: bleu,
                                ),
                              ),

                              title: Text(
                                commande['numero']?.toString() ?? 'Commande',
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
                                ...lignes.map((ligne) {
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                      ligne['medicament_nom']?.toString() ??
                                          'Médicament',
                                    ),
                                    subtitle: Text(
                                      'Quantité : ${ligne['quantite']} | '
                                      'Prix unitaire : ${ligne['prix_unitaire']} FCFA',
                                    ),
                                  );
                                }),

                                if (commande['statut'] == 'BROUILLON')
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        onPressed: () {
                                          validerCommande(
                                            Map<String, dynamic>.from(
                                              commande,
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.send),
                                        label: const Text(
                                          'Valider et envoyer',
                                        ),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: bleu,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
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