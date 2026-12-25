import 'package:flutter/material.dart';

import '../../services/pharmacie_service.dart';
import '../../services/utilisateur_service.dart';

class FournisseursPage extends StatefulWidget {
  final UtilisateurService service;

  const FournisseursPage({
    super.key,
    required this.service,
  });

  @override
  State<FournisseursPage> createState() => _FournisseursPageState();
}

class _FournisseursPageState extends State<FournisseursPage> {
  static const Color bleu = Color(0xFF123B68);

  late final PharmacieService api = PharmacieService(widget.service);

  bool chargement = false;
  String? erreur;
  List<dynamic> fournisseurs = [];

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
      final liste = await api.obtenirFournisseurs();

      if (!mounted) return;

      setState(() {
        fournisseurs = liste;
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

  Future<void> ajouterFournisseur() async {
    final formulaire = GlobalKey<FormState>();

    final nom = TextEditingController();
    final telephone = TextEditingController();
    final adresse = TextEditingController();
    final email = TextEditingController();
    final contact = TextEditingController();

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajouter un fournisseur'),
        content: SingleChildScrollView(
          child: Form(
            key: formulaire,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nom,
                  decoration: const InputDecoration(
                    labelText: 'Nom du fournisseur',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty
                          ? 'Le nom est obligatoire'
                          : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: telephone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Téléphone',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty
                          ? 'Le téléphone est obligatoire'
                          : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: adresse,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Adresse',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty
                          ? 'L’adresse est obligatoire'
                          : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Adresse e-mail (facultatif)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: contact,
                  decoration: const InputDecoration(
                    labelText: 'Personne à contacter (facultatif)',
                    border: OutlineInputBorder(),
                  ),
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
    );

    if (confirme == true) {
      try {
        await api.creerFournisseur({
          'nom': nom.text.trim(),
          'telephone': telephone.text.trim(),
          'adresse': adresse.text.trim(),
          'email': email.text.trim(),
          'personne_contact': contact.text.trim(),
          'actif': true,
        });

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fournisseur enregistré avec succès.'),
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

    nom.dispose();
    telephone.dispose();
    adresse.dispose();
    email.dispose();
    contact.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Gestion des fournisseurs'),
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
        onPressed: ajouterFournisseur,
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
              : fournisseurs.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucun fournisseur enregistré.',
                        style: TextStyle(fontSize: 16),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: charger,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: fournisseurs.length,
                        itemBuilder: (context, index) {
                          final fournisseur = fournisseurs[index];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE5EDF6),
                                child: Icon(
                                  Icons.local_shipping,
                                  color: bleu,
                                ),
                              ),
                              title: Text(
                                fournisseur['nom']?.toString() ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'Téléphone : ${fournisseur['telephone'] ?? ''}\n'
                                'Adresse : ${fournisseur['adresse'] ?? ''}\n'
                                'Email : ${fournisseur['email'] ?? 'Non renseigné'}\n'
                                'Contact : ${fournisseur['personne_contact'] ?? 'Non renseigné'}',
                              ),
                              isThreeLine: true,
                              trailing: Icon(
                                fournisseur['actif'] == true
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color: fournisseur['actif'] == true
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