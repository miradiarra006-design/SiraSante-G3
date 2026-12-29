import 'package:flutter/material.dart';

import '../../services/utilisateur_service.dart';
import 'medicaments_page.dart';
import 'fournisseurs_page.dart';
import 'commandes_page.dart';
import 'receptions_page.dart';
import 'stock_page.dart';
import 'prelevement_page.dart';
import 'delivrances_page.dart';

class PharmaciePage extends StatelessWidget {
  final UtilisateurService service;

  const PharmaciePage({
    super.key,
    required this.service,
  });

  static const Color bleu = Color(0xFF123B68);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: const Text('Module Pharmacie'),
          backgroundColor: bleu,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            isScrollable: true,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(
                icon: Icon(Icons.medication),
                text: 'Médicaments',
              ),
              Tab(
                icon: Icon(Icons.local_shipping),
                text: 'Fournisseurs',
              ),
              Tab(
                icon: Icon(Icons.shopping_cart),
                text: 'Commandes',
              ),
              Tab(
                icon: Icon(Icons.inventory),
                text: 'Réceptions',
              ),
              Tab(
                icon: Icon(Icons.warehouse),
                text: 'Stock',
              ),
              Tab(
                icon: Icon(Icons.medical_services),
                text: 'Prélèvement FEFO',
              ),
              Tab(
                icon: Icon(Icons.medication_liquid),
                text: 'Délivrances',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            MedicamentsPage(service: service),
            FournisseursPage(service: service),
            CommandesPage(service: service),
            ReceptionsPage(service: service),
            StockPage(service: service),
            PrelevementPage(service: service),
            DelivrancesPage(service: service),
          ],
        ),
      ),
    );
  }
}
