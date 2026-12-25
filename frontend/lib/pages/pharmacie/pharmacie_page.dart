import 'package:flutter/material.dart';

import '../../services/utilisateur_service.dart';
import 'medicaments_page.dart';
import 'fournisseurs_page.dart';
import 'commandes_page.dart';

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
      length: 3,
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
            ],
          ),
        ),
        body: TabBarView(
          children: [
            MedicamentsPage(service: service),
            FournisseursPage(service: service),
            CommandesPage(service: service),
          ],
        ),
      ),
    );
  }
}