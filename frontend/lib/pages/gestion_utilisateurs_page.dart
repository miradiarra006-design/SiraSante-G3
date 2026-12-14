import 'package:flutter/material.dart';
import '../services/utilisateur_service.dart';
import 'connexion_page.dart';

class GestionUtilisateursPage extends StatefulWidget {
  final UtilisateurService service;

  const GestionUtilisateursPage({
    super.key,
    required this.service,
  });

  @override
  State<GestionUtilisateursPage> createState() =>
      _GestionUtilisateursPageState();
}

class _GestionUtilisateursPageState
    extends State<GestionUtilisateursPage> {
  List<dynamic> utilisateurs = [];
  bool chargement = true;

  final List<String> roles = [
    'Administrateur',
    'Médecin',
    'Sage-femme',
    'Infirmier',
    "Agent d'accueil",
    'Caissier',
    'Pharmacien',
    'Responsable',
    'Agent suivi CPN',
  ];

  @override
  void initState() {
    super.initState();
    chargerUtilisateurs();
  }

  Future<void> chargerUtilisateurs() async {
    try {
      final resultat = await widget.service.obtenirUtilisateurs();

      if (!mounted) return;

      setState(() {
        utilisateurs = resultat;
        chargement = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => chargement = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur de chargement : $e')),
      );
    }
  }

  Future<void> ouvrirFormulaire({
    Map<String, dynamic>? utilisateur,
  }) async {
    final username = TextEditingController(
      text: utilisateur?['username'] ?? '',
    );
    final nom = TextEditingController(
      text: utilisateur?['last_name'] ?? '',
    );
    final prenom = TextEditingController(
      text: utilisateur?['first_name'] ?? '',
    );
    final telephone = TextEditingController(
      text: utilisateur?['telephone'] ?? '',
    );
    final password = TextEditingController();

    String? role = utilisateur?['role'];
    bool actif = utilisateur?['is_active'] ?? true;
    bool enregistrer = false;

    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                utilisateur == null
                    ? 'Créer un utilisateur'
                    : 'Modifier un utilisateur',
              ),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(
                          controller: username,
                          decoration: const InputDecoration(
                            labelText: 'Identifiant',
                          ),
                          validator: (v) =>
                              v == null || v.trim().isEmpty
                                  ? 'Identifiant obligatoire'
                                  : null,
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: nom,
                          decoration: const InputDecoration(
                            labelText: 'Nom',
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: prenom,
                          decoration: const InputDecoration(
                            labelText: 'Prénom',
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: telephone,
                          decoration: const InputDecoration(
                            labelText: 'Téléphone',
                          ),
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 12),

                        if (utilisateur == null) ...[
                          TextFormField(
                            controller: password,
                            decoration: const InputDecoration(
                              labelText: 'Mot de passe',
                            ),
                            obscureText: true,
                            validator: (v) =>
                                v == null || v.isEmpty
                                    ? 'Mot de passe obligatoire'
                                    : null,
                          ),
                          const SizedBox(height: 12),
                        ],

                        DropdownButtonFormField<String>(
                          initialValue:
                              roles.contains(role) ? role : null,
                          decoration: const InputDecoration(
                            labelText: 'Rôle',
                          ),
                          items: roles.map((r) {
                            return DropdownMenuItem(
                              value: r,
                              child: Text(r),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setDialogState(() => role = value);
                          },
                          validator: (value) =>
                              value == null ? 'Choisissez un rôle' : null,
                        ),

                        if (utilisateur != null)
                          SwitchListTile(
                            title: const Text('Compte actif'),
                            value: actif,
                            onChanged: (value) {
                              setDialogState(() => actif = value);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: enregistrer
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          setDialogState(() => enregistrer = true);

                          final donnees = <String, dynamic>{
                            'username': username.text.trim(),
                            'last_name': nom.text.trim(),
                            'first_name': prenom.text.trim(),
                            'telephone': telephone.text.trim(),
                            'role': role,
                          };

                          if (utilisateur == null) {
                            donnees['password'] = password.text;
                          } else {
                            donnees['is_active'] = actif;
                          }

                          try {
                            if (utilisateur == null) {
                              await widget.service.creerUtilisateur(
                                donnees,
                              );
                            } else {
                              await widget.service.modifierUtilisateur(
                                utilisateur['id'],
                                donnees,
                              );
                            }

                            if (!mounted ||
                                !dialogContext.mounted) {
                              return;
                            }

                            Navigator.pop(dialogContext);

                            await chargerUtilisateurs();

                           if (!context.mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  utilisateur == null
                                      ? 'Utilisateur créé avec succès.'
                                      : 'Utilisateur modifié avec succès.',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                          } catch (e) {
                            if (!dialogContext.mounted) return;

                            setDialogState(
                              () => enregistrer = false,
                            );

                            ScaffoldMessenger.of(
                              dialogContext,
                            ).showSnackBar(
                              SnackBar(
                                content: Text('Erreur : $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                  child: enregistrer
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );

    username.dispose();
    nom.dispose();
    prenom.dispose();
    telephone.dispose();
    password.dispose();
  }

  Future<void> changerEtat(
    Map<String, dynamic> utilisateur,
  ) async {
    final nouvelEtat = !(utilisateur['is_active'] as bool);

    try {
      await widget.service.modifierUtilisateur(
        utilisateur['id'],
        {'is_active': nouvelEtat},
      );

      await chargerUtilisateurs();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nouvelEtat ? 'Compte activé.' : 'Compte désactivé.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e')),
      );
    }
  }

  void deconnecter() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const ConnexionPage(),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF087F5B),
        foregroundColor: Colors.white,
        title: const Text(
          'SiraSanté | Gestion des utilisateurs',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: chargerUtilisateurs,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: deconnecter,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Gestion des comptes',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Créer, consulter et gérer les comptes du personnel.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.people,
                            color: Color(0xFF087F5B),
                            size: 30,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${utilisateurs.length}',
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Text('Comptes enregistrés'),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.verified_user,
                            color: Colors.green,
                            size: 30,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${utilisateurs.where((u) => u['is_active'] == true).length}',
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Text('Comptes actifs'),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => ouvrirFormulaire(),
                icon: const Icon(Icons.person_add),
                label: const Text('Ajouter un utilisateur'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF087F5B),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(15),
                ),
              ),
            ),

            const SizedBox(height: 15),

            Expanded(
              child: chargement
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : utilisateurs.isEmpty
                      ? const Center(
                          child: Text('Aucun utilisateur enregistré.'),
                        )
                      : ListView.builder(
                          itemCount: utilisateurs.length,
                          itemBuilder: (context, index) {
                            final u = Map<String, dynamic>.from(
                              utilisateurs[index],
                            );

                            final estActif =
                                u['is_active'] == true;

                            return Card(
                              margin: const EdgeInsets.only(
                                bottom: 10,
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor:
                                      const Color(0xFFE0F2EA),
                                  child: Text(
                                    (u['first_name'] ?? 'U')
                                            .toString()
                                            .isNotEmpty
                                        ? u['first_name']
                                            .toString()[0]
                                            .toUpperCase()
                                        : 'U',
                                    style: const TextStyle(
                                      color: Color(0xFF087F5B),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  '${u['first_name'] ?? ''} ${u['last_name'] ?? ''}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  '${u['username']} • ${u['role'] ?? 'Sans rôle'}\n'
                                  '${u['telephone'] ?? ''}',
                                ),
                                isThreeLine: true,
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'modifier') {
                                      ouvrirFormulaire(
                                        utilisateur: u,
                                      );
                                    } else if (value == 'etat') {
                                      changerEtat(u);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'modifier',
                                      child: Text('Modifier'),
                                    ),
                                    PopupMenuItem(
                                      value: 'etat',
                                      child: Text(
                                        estActif
                                            ? 'Désactiver'
                                            : 'Activer',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}