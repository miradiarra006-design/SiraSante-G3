
import 'package:flutter/material.dart';
import '../services/utilisateur_service.dart';
import 'connexion_page.dart';

class GestionUtilisateursPage extends StatefulWidget {
  final UtilisateurService service;

  /// Quand cette page est affichée à l'intérieur du tableau de bord
  /// (IndexedStack), elle ne doit pas construire son propre Scaffold, son
  /// propre menu latéral ni son propre en-tête : sinon le menu et la barre
  /// de titre apparaissent en double et « Accueil » fait Navigator.pop()
  /// sur le tableau de bord lui-même (écran vide).
  final bool integre;

  const GestionUtilisateursPage({
    super.key,
    required this.service,
    this.integre = false,
  });

  @override
  State<GestionUtilisateursPage> createState() =>
      _GestionUtilisateursPageState();
}

class _GestionUtilisateursPageState
    extends State<GestionUtilisateursPage> {
  static const bleu = Color(0xFF123B68);
  static const jaune = Color(0xFFE9B84C);
  static const fond = Color(0xFFF4F7FA);
  static const vert = Color(0xFF087F5B);

  final _formKey = GlobalKey<FormState>();

  final username = TextEditingController();
  final nom = TextEditingController();
  final prenom = TextEditingController();
  final telephone = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();

  List<dynamic> utilisateurs = [];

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

  String? role;
  Map<String, dynamic>? utilisateurEnCours;

  bool actif = true;
  bool afficherFormulaire = true;
  bool chargement = true;
  bool enregistrer = false;
  bool masquerPassword = true;
  bool masquerConfirmation = true;

  @override
  void initState() {
    super.initState();
    chargerUtilisateurs();
  }

  @override
  void dispose() {
    username.dispose();
    nom.dispose();
    prenom.dispose();
    telephone.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  void notifier(String message, {bool erreur = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: erreur ? Colors.red : vert,
      ),
    );
  }

  Future<void> chargerUtilisateurs() async {
    try {
      final resultat =
          await widget.service.obtenirUtilisateurs();

      if (!mounted) return;

      setState(() {
        utilisateurs = resultat;
        chargement = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => chargement = false);
      notifier('Erreur de chargement : $e', erreur: true);
    }
  }

  void viderFormulaire() {
    username.clear();
    nom.clear();
    prenom.clear();
    telephone.clear();
    password.clear();
    confirmation.clear();

    setState(() {
      role = null;
      actif = true;
      utilisateurEnCours = null;
      afficherFormulaire = false;
    });
  }

  void nouveauUtilisateur() {
    username.clear();
    nom.clear();
    prenom.clear();
    telephone.clear();
    password.clear();
    confirmation.clear();

    setState(() {
      utilisateurEnCours = null;
      role = null;
      actif = true;
      afficherFormulaire = true;
    });
  }

  void modifierUtilisateur(Map<String, dynamic> u) {
    username.text = u['username']?.toString() ?? '';
    nom.text = u['last_name']?.toString() ?? '';
    prenom.text = u['first_name']?.toString() ?? '';
    telephone.text = u['telephone']?.toString() ?? '';
    password.clear();
    confirmation.clear();

    setState(() {
      utilisateurEnCours = u;
      role = roles.contains(u['role']) ? u['role'] : null;
      actif = u['is_active'] == true;
      afficherFormulaire = true;
    });
  }

  Future<void> sauvegarderUtilisateur() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => enregistrer = true);

    final messenger = ScaffoldMessenger.of(context);

    final donnees = <String, dynamic>{
      'username': username.text.trim(),
      'last_name': nom.text.trim(),
      'first_name': prenom.text.trim(),
      'telephone': telephone.text.trim(),
      'role': role,
    };

    final modification = utilisateurEnCours != null;

    if (!modification) {
      donnees['password'] = password.text;
    } else {
      donnees['is_active'] = actif;
    }

    try {
      if (modification) {
        await widget.service.modifierUtilisateur(
          utilisateurEnCours!['id'],
          donnees,
        );
      } else {
        await widget.service.creerUtilisateur(donnees);
      }

      if (!mounted) return;

      await widget.service.obtenirUtilisateurs().then((resultat) {
        if (mounted) {
          setState(() => utilisateurs = resultat);
        }
      });

      if (!mounted) return;

      setState(() {
        afficherFormulaire = false;
        utilisateurEnCours = null;
        enregistrer = false;
      });

      username.clear();
      nom.clear();
      prenom.clear();
      telephone.clear();
      password.clear();
      confirmation.clear();

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            modification
                ? 'Utilisateur modifié avec succès.'
                : 'Utilisateur créé avec succès.',
          ),
          backgroundColor: vert,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => enregistrer = false);

      messenger.showSnackBar(
        SnackBar(
          content: Text('Erreur : $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> changerEtat(
    Map<String, dynamic> utilisateur,
  ) async {
    final nouvelEtat = utilisateur['is_active'] != true;

    try {
      await widget.service.modifierUtilisateur(
        utilisateur['id'],
        {'is_active': nouvelEtat},
      );

      await chargerUtilisateurs();

      if (!mounted) return;

      notifier(
        nouvelEtat ? 'Compte activé.' : 'Compte désactivé.',
      );
    } catch (e) {
      if (!mounted) return;
      notifier('Erreur : $e', erreur: true);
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

  Widget champ({
    required String titre,
    required TextEditingController controller,
    required String indication,
    IconData? icone,
    TextInputType type = TextInputType.text,
    bool obligatoire = false,
    bool motDePasse = false,
    bool? masquer,
    VoidCallback? changerVisibilite,
    String? Function(String?)? validation,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: const TextStyle(
              color: Color(0xFF263238),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            children: [
              TextSpan(text: titre),
              if (obligatoire)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: Colors.red),
                ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          keyboardType: type,
          obscureText: motDePasse && (masquer ?? true),
          validator: validation ??
              (obligatoire
                  ? (v) => v == null || v.trim().isEmpty
                      ? '$titre est obligatoire.'
                      : null
                  : null),
          decoration: InputDecoration(
            hintText: indication,
            prefixIcon: icone == null ? null : Icon(icone),
            suffixIcon: motDePasse
                ? IconButton(
                    onPressed: changerVisibilite,
                    icon: Icon(
                      (masquer ?? true)
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ),
      ],
    );
  }

  Widget construireFormulaire() {
    final modification = utilisateurEnCours != null;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      modification
                          ? 'Modifier un utilisateur'
                          : 'Créer un utilisateur',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: bleu,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: enregistrer ? null : viderFormulaire,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              LayoutBuilder(
                builder: (context, contraintes) {
                  final deuxColonnes =
                      contraintes.maxWidth > 650;

                  final largeur = deuxColonnes
                      ? (contraintes.maxWidth - 16) / 2
                      : contraintes.maxWidth;

                  Widget cellule(Widget enfant) {
                    return SizedBox(
                      width: largeur,
                      child: enfant,
                    );
                  }

                  return Wrap(
                    spacing: 16,
                    runSpacing: 18,
                    children: [
                      cellule(champ(
                        titre: 'Nom',
                        controller: nom,
                        indication: 'Exemple : Diallo',
                        obligatoire: true,
                      )),
                      cellule(champ(
                        titre: 'Prénom',
                        controller: prenom,
                        indication: 'Exemple : Awa',
                        obligatoire: true,
                      )),
                      cellule(champ(
                        titre: 'Identifiant',
                        controller: username,
                        indication: 'Identifiant de connexion',
                        obligatoire: true,
                        icone: Icons.person_outline,
                      )),
                      cellule(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Rôle *',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 7),
                            DropdownButtonFormField<String>(
                              initialValue: role,
                              isExpanded: true,
                              decoration: InputDecoration(
                                hintText: 'Sélectionner un rôle',
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9),
                                  borderSide: BorderSide(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                              ),
                              items: roles.map((r) {
                                return DropdownMenuItem(
                                  value: r,
                                  child: Text(r),
                                );
                              }).toList(),
                              onChanged: (v) {
                                setState(() => role = v);
                              },
                              validator: (v) =>
                                  v == null ? 'Choisissez un rôle.' : null,
                            ),
                          ],
                        ),
                      ),
                      cellule(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Statut',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Container(
                              height: 54,
                              alignment: Alignment.centerLeft,
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                activeThumbColor: bleu,
                                title: Text(actif ? 'Actif' : 'Inactif'),
                                value: actif,
                                onChanged: (v) {
                                  setState(() => actif = v);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      cellule(champ(
                        titre: 'Téléphone',
                        controller: telephone,
                        indication: 'Exemple : 76000000',
                        type: TextInputType.phone,
                      )),
                      if (!modification) ...[
                        cellule(champ(
                          titre: 'Mot de passe',
                          controller: password,
                          indication: 'Saisir un mot de passe',
                          obligatoire: true,
                          motDePasse: true,
                          masquer: masquerPassword,
                          changerVisibilite: () {
                            setState(() {
                              masquerPassword = !masquerPassword;
                            });
                          },
                        )),
                        cellule(champ(
                          titre: 'Confirmer le mot de passe',
                          controller: confirmation,
                          indication: 'Confirmer le mot de passe',
                          obligatoire: true,
                          motDePasse: true,
                          masquer: masquerConfirmation,
                          changerVisibilite: () {
                            setState(() {
                              masquerConfirmation =
                                  !masquerConfirmation;
                            });
                          },
                          validation: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Confirmez le mot de passe.';
                            }
                            if (v != password.text) {
                              return 'Les mots de passe ne correspondent pas.';
                            }
                            return null;
                          },
                        )),
                      ],
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: enregistrer ? null : viderFormulaire,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.black87,
                        minimumSize: const Size(0, 45),
                        side: BorderSide(color: Colors.grey.shade400),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('Annuler'),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: enregistrer
                          ? null
                          : sauvegarderUtilisateur,
                      icon: enregistrer
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save),
                      label: Text(
                        enregistrer ? 'Enregistrement...' : 'Enregistrer',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: bleu,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 45),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget construireTableau() {
    if (chargement) {
      return const Center(child: CircularProgressIndicator());
    }

    if (utilisateurs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(30),
        child: Center(
          child: Text('Aucun utilisateur enregistré.'),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(
          const Color(0xFFF1F4F8),
        ),
        columnSpacing: 30,
        columns: const [
          DataColumn(label: Text('Nom')),
          DataColumn(label: Text('Prénom')),
          DataColumn(label: Text('Identifiant')),
          DataColumn(label: Text('Rôle')),
          DataColumn(label: Text('Statut')),
          DataColumn(label: Text('Actions')),
        ],
        rows: utilisateurs.map((element) {
          final u = Map<String, dynamic>.from(element);
          final estActif = u['is_active'] == true;

          return DataRow(
            cells: [
              DataCell(Text(u['last_name']?.toString() ?? '')),
              DataCell(Text(u['first_name']?.toString() ?? '')),
              DataCell(Text(u['username']?.toString() ?? '')),
              DataCell(Text(u['role']?.toString() ?? '')),
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: estActif
                        ? const Color(0xFFE1F5E9)
                        : const Color(0xFFFFE8E8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    estActif ? 'Actif' : 'Inactif',
                    style: TextStyle(
                      color: estActif
                          ? Colors.green.shade800
                          : Colors.red.shade800,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              DataCell(
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Modifier',
                      onPressed: () => modifierUtilisateur(u),
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: bleu,
                      ),
                    ),
                    IconButton(
                      tooltip: estActif ? 'Désactiver' : 'Activer',
                      onPressed: () => changerEtat(u),
                      icon: Icon(
                        estActif
                            ? Icons.person_off_outlined
                            : Icons.person_outline,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget construireMenu() {
    return Container(
      width: 215,
      color: bleu,
      child: Column(
        children: [
          const SizedBox(height: 25),
          const Icon(
            Icons.health_and_safety,
            color: Colors.white,
            size: 45,
          ),
          const Text(
            'SiraSanté',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 22,
            ),
          ),
          const Text(
            'CSCOM Benkadi',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 35),
          ListTile(
            leading: const Icon(Icons.home, color: Colors.white),
            title: const Text(
              'Accueil',
              style: TextStyle(color: Colors.white),
            ),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            selected: true,
            selectedTileColor: jaune,
            leading: const Icon(Icons.people, color: bleu),
            title: const Text(
              'Utilisateurs',
              style: TextStyle(
                color: bleu,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.white),
            title: const Text(
              'Déconnexion',
              style: TextStyle(color: Colors.white),
            ),
            onTap: deconnecter,
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget construireContenu() {
    return LayoutBuilder(
      builder: (context, contraintes) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Gestion des rôles',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: bleu,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: nouveauUtilisateur,
                    icon: const Icon(Icons.add),
                    label: const Text('Nouveau'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: bleu,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              if (afficherFormulaire) ...[
                construireFormulaire(),
                const SizedBox(height: 22),
              ],

              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Liste des utilisateurs',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: bleu,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Actualiser',
                            onPressed: chargerUtilisateurs,
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (contraintes.maxWidth < 600)
                        ...utilisateurs.map((element) {
                          final u = Map<String, dynamic>.from(element);
                          final estActif = u['is_active'] == true;

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${u['last_name'] ?? ''} ${u['first_name'] ?? ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${u['role'] ?? ''} • ${estActif ? 'Actif' : 'Inactif'}',
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) {
                                if (v == 'modifier') {
                                  modifierUtilisateur(u);
                                } else {
                                  changerEtat(u);
                                }
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'modifier',
                                  child: Text('Modifier'),
                                ),
                                PopupMenuItem(
                                  value: 'etat',
                                  child: Text(
                                    estActif ? 'Désactiver' : 'Activer',
                                  ),
                                ),
                              ],
                            ),
                          );
                        })
                      else
                        construireTableau(),
                      if (!chargement && utilisateurs.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'Aucun utilisateur enregistré.',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, contraintes) {
        final mobile = contraintes.maxWidth < 800;

        if (widget.integre) {
          return ColoredBox(
            color: fond,
            child: construireContenu(),
          );
        }

        return Scaffold(
          backgroundColor: fond,
          drawer: mobile
              ? Drawer(child: construireMenu())
              : null,
          body: Row(
            children: [
              if (!mobile) construireMenu(),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 65,
                      color: bleu,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                      ),
                      child: Row(
                        children: [
                          if (mobile)
                            Builder(
                              builder: (context) => IconButton(
                                onPressed: () {
                                  Scaffold.of(context).openDrawer();
                                },
                                icon: const Icon(
                                  Icons.menu,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          const Expanded(
                            child: Text(
                              'SiraSanté - CSCOM Benkadi  |  Gestion des rôles (création d’un compte)',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Déconnexion',
                            onPressed: deconnecter,
                            icon: const Icon(
                              Icons.logout,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: construireContenu()),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
