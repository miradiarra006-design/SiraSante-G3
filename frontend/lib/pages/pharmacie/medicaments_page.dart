import 'package:flutter/material.dart';

import '../../services/pharmacie_service.dart';
import '../../services/utilisateur_service.dart';

class MedicamentsPage extends StatefulWidget {
  final UtilisateurService service;

  const MedicamentsPage({
    super.key,
    required this.service,
  });

  @override
  State<MedicamentsPage> createState() => _MedicamentsPageState();
}

class _MedicamentsPageState extends State<MedicamentsPage> {
  static const Color bleu = Color(0xFF123B68);

  late final PharmacieService api = PharmacieService(widget.service);

  bool chargement = false;
  String? erreur;
  List<dynamic> medicaments = [];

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
      final liste = await api.obtenirMedicaments();

      if (!mounted) return;

      setState(() {
        medicaments = liste;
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

  Future<void> ajouterMedicament() async {
    final formulaire = GlobalKey<FormState>();

    final code = TextEditingController();
    final nom = TextEditingController();
    final dosage = TextEditingController();
    final unite = TextEditingController();

    String forme = 'COMPRIME';

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, actualiser) => AlertDialog(
          title: const Text('Ajouter un médicament'),
          content: SingleChildScrollView(
            child: Form(
              key: formulaire,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: code,
                    decoration: const InputDecoration(
                      labelText: 'Code du médicament',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty
                            ? 'Le code est obligatoire'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nom,
                    decoration: const InputDecoration(
                      labelText: 'Nom du médicament',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty
                            ? 'Le nom est obligatoire'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: dosage,
                    decoration: const InputDecoration(
                      labelText: 'Dosage (ex : 500 mg)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: forme,
                    decoration: const InputDecoration(
                      labelText: 'Forme',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'COMPRIME',
                        child: Text('Comprimé'),
                      ),
                      DropdownMenuItem(
                        value: 'GELULE',
                        child: Text('Gélule'),
                      ),
                      DropdownMenuItem(
                        value: 'SIROP',
                        child: Text('Sirop'),
                      ),
                      DropdownMenuItem(
                        value: 'INJECTABLE',
                        child: Text('Injectable'),
                      ),
                      DropdownMenuItem(
                        value: 'POMMADE',
                        child: Text('Pommade'),
                      ),
                      DropdownMenuItem(
                        value: 'AUTRE',
                        child: Text('Autre'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        actualiser(() => forme = v);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: unite,
                    decoration: const InputDecoration(
                      labelText: 'Unité (ex : boîte, flacon)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty
                            ? 'L’unité est obligatoire'
                            : null,
                  ),
                ],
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
        await api.creerMedicament({
          'code': code.text.trim(),
          'nom': nom.text.trim(),
          'dosage': dosage.text.trim(),
          'forme': forme,
          'unite': unite.text.trim(),
          'actif': true,
        });

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Médicament enregistré avec succès.'),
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

    code.dispose();
    nom.dispose();
    dosage.dispose();
    unite.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Gestion des médicaments'),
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
        onPressed: ajouterMedicament,
        backgroundColor: bleu,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Ajouter'),
      ),
      body: chargement
          ? const Center(child: CircularProgressIndicator())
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
              : medicaments.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucun médicament enregistré.',
                        style: TextStyle(fontSize: 16),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: charger,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: medicaments.length,
                        itemBuilder: (context, index) {
                          final medicament = medicaments[index];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE5EDF6),
                                child: Icon(
                                  Icons.medication,
                                  color: bleu,
                                ),
                              ),
                              title: Text(
                                medicament['nom']?.toString() ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'Code : ${medicament['code'] ?? ''}\n'
                                'Dosage : ${medicament['dosage'] ?? 'Non précisé'}\n'
                                'Forme : ${medicament['forme'] ?? ''}\n'
                                'Unité : ${medicament['unite'] ?? ''}',
                              ),
                              isThreeLine: true,
                              trailing: Icon(
                                medicament['actif'] == true
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color: medicament['actif'] == true
                                    ? Colors.green
                                    : Colors.grey,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}