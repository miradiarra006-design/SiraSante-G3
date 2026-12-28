import 'package:flutter/material.dart';

import '../../services/utilisateur_service.dart';
import '../../services/pharmacie_service.dart';

class StockPage extends StatefulWidget {
  final UtilisateurService service;

  const StockPage({
    super.key,
    required this.service,
  });

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  late final PharmacieService pharmacieService;

  List<dynamic> stocks = [];
  bool chargement = true;
  String? erreur;

  @override
  void initState() {
    super.initState();
    pharmacieService = PharmacieService(widget.service);
    chargerStock();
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
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.toString();
        chargement = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: chargerStock,
        child: chargement
            ? const Center(child: CircularProgressIndicator())
            : erreur != null
                ? ListView(
                    children: [
                      const SizedBox(height: 100),
                      Center(child: Text(erreur!)),
                      Center(
                        child: TextButton(
                          onPressed: chargerStock,
                          child: const Text('Réessayer'),
                        ),
                      ),
                    ],
                  )
                : stocks.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 120),
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 60,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 12),
                          Center(
                            child: Text('Aucun stock disponible.'),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: stocks.length,
                        itemBuilder: (context, index) {
                          final stock = stocks[index];

                          final nom =
                              stock['medicament_nom'] ?? 'Médicament';
                          final code =
                              stock['medicament_code'] ?? '';
                          final unite =
                              stock['medicament_unite'] ?? '';
                          final quantite =
                              stock['quantite'] ?? 0;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: const CircleAvatar(
                                child: Icon(Icons.medication),
                              ),
                              title: Text(
                                nom.toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'Code : $code\nUnité : $unite',
                              ),
                              isThreeLine: true,
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    quantite.toString(),
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const Text('En stock'),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
