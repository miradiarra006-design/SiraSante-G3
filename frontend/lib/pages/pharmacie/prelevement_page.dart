import 'package:flutter/material.dart';

import '../../services/utilisateur_service.dart';
import '../../services/pharmacie_service.dart';

class PrelevementPage extends StatefulWidget {
  final UtilisateurService service;

  const PrelevementPage({
    super.key,
    required this.service,
  });

  @override
  State<PrelevementPage> createState() => _PrelevementPageState();
}

class _PrelevementPageState extends State<PrelevementPage> {
  late final PharmacieService pharmacieService;

  List<dynamic> stocks = [];

  int? medicamentSelectionne;
  final TextEditingController quantiteController =
      TextEditingController();

  bool chargement = true;
  bool prelevementEnCours = false;
  String? erreur;

  Map<String, dynamic>? resultatPrelevement;

  static const Color bleu = Color(0xFF123B68);

  @override
  void initState() {
    super.initState();
    pharmacieService = PharmacieService(widget.service);
    chargerStock();
  }

  @override
  void dispose() {
    quantiteController.dispose();
    super.dispose();
  }

  Future<void> chargerStock() async {
    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final resultat = await pharmacieService.obtenirStock();

      if (!mounted) return;

      setState(() {
        stocks = resultat;
        chargement = false;

        if (!stocks.any(
          (stock) => stock['medicament'] == medicamentSelectionne,
        )) {
          medicamentSelectionne = null;
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.toString();
        chargement = false;
      });
    }
  }

  Map<String, dynamic>? get stockSelectionne {
    if (medicamentSelectionne == null) return null;

    for (final stock in stocks) {
      if (stock['medicament'] == medicamentSelectionne) {
        return Map<String, dynamic>.from(stock);
      }
    }

    return null;
  }

  Future<void> effectuerPrelevement() async {
    final quantite = int.tryParse(quantiteController.text.trim());

    if (medicamentSelectionne == null) {
      afficherMessage('Veuillez choisir un médicament.');
      return;
    }

    if (quantite == null || quantite <= 0) {
      afficherMessage('Saisissez une quantité entière supérieure à zéro.');
      return;
    }

    setState(() {
      prelevementEnCours = true;
      resultatPrelevement = null;
    });

    try {
      final resultat = await pharmacieService.preleverFEFO(
        medicamentId: medicamentSelectionne!,
        quantite: quantite,
      );

      if (!mounted) return;

      setState(() {
        resultatPrelevement = resultat;
        prelevementEnCours = false;
        quantiteController.clear();
      });

      afficherMessage('Prélèvement effectué avec succès.');

      await chargerStock();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        prelevementEnCours = false;
      });

      afficherMessage(
        e.toString().replaceFirst('Exception: ', ''),
        erreur: true,
      );
    }
  }

  void afficherMessage(String message, {bool erreur = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: erreur ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: chargement
          ? const Center(child: CircularProgressIndicator())
          : erreur != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(erreur!),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: chargerStock,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: chargerStock,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Nouveau prélèvement',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: bleu,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Le système sélectionne automatiquement '
                                'les lots selon leur date de péremption '
                                '(FEFO).',
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'Médicament',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<int>(
                                initialValue: medicamentSelectionne,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  hintText: 'Choisir un médicament',
                                ),
                                items: stocks.map((stock) {
                                  final id = stock['medicament'] as int;
                                  final nom =
                                      stock['medicament_nom'] ?? 'Médicament';
                                  final code =
                                      stock['medicament_code'] ?? '';

                                  return DropdownMenuItem<int>(
                                    value: id,
                                    child: Text(
                                      '$nom ($code)',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: prelevementEnCours
                                    ? null
                                    : (value) {
                                        setState(() {
                                          medicamentSelectionne = value;
                                          resultatPrelevement = null;
                                        });
                                      },
                              ),
                              const SizedBox(height: 16),
                              if (stockSelectionne != null)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Stock total enregistré : '
                                    '${stockSelectionne!['quantite']} '
                                    '${stockSelectionne!['medicament_unite'] ?? ''}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 16),
                              const Text(
                                'Quantité à prélever',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: quantiteController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  hintText: 'Exemple : 10',
                                  prefixIcon: Icon(Icons.numbers),
                                ),
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: prelevementEnCours ||
                                          stocks.isEmpty
                                      ? null
                                      : effectuerPrelevement,
                                  icon: prelevementEnCours
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.inventory),
                                  label: Text(
                                    prelevementEnCours
                                        ? 'Prélèvement en cours...'
                                        : 'Effectuer le prélèvement',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: bleu,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.all(15),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (stocks.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'Aucun médicament disponible dans le stock.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      if (resultatPrelevement != null)
                        _construireResultat(),
                    ],
                  ),
                ),
    );
  }

  Widget _construireResultat() {
    final lots =
        resultatPrelevement!['lots_preleves'] as List<dynamic>? ?? [];

    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'Prélèvement confirmé',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Quantité prélevée : '
              '${resultatPrelevement!['quantite_prelevee']}',
            ),
            const Divider(height: 24),
            const Text(
              'Lots utilisés selon FEFO',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...lots.map((lot) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.inventory_2,
                  color: bleu,
                ),
                title: Text('Lot : ${lot['numero_lot']}'),
                subtitle: Text(
                  'Péremption : ${lot['date_peremption']}',
                ),
                trailing: Text(
                  '${lot['quantite_prelevee']} prélevé(s)',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
