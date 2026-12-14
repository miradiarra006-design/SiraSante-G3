import 'package:flutter/material.dart';
import '../services/utilisateur_service.dart';
import 'gestion_utilisateurs_page.dart';
import 'dossiers_medicaux/liste_patients_page.dart';
import 'enregistrer_patient_page.dart';

class ConnexionPage extends StatefulWidget {
  const ConnexionPage({super.key});

  @override
  State<ConnexionPage> createState() => _ConnexionPageState();
}

class _ConnexionPageState extends State<ConnexionPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  final UtilisateurService service = UtilisateurService();

  bool chargement = false;
  bool masquerMotDePasse = true;

  // ==========================================
  // CONNEXION ET REDIRECTION SELON LE RÔLE
  // ==========================================
  Future<void> connecter() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      chargement = true;
    });

    try {
      service.definirAuthentification(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      final profil = await service.obtenirMonProfil();

      if (!mounted) return;

      final role = profil['role']?.toString();

      Widget? destination;

      // Administrateur
      if (role == 'Administrateur') {
        destination = GestionUtilisateursPage(
          service: service,
        );
      }
      // Médecin et Sage-femme
      else if (role == 'Médecin' || role == 'Sage-femme') {
        destination = ListePatientsPage(
          service: service,
        );
      }
      // Agent d'accueil — US04
      else if (role == "Agent d'accueil") {
        destination = EnregistrerPatientPage(
          service: service,
        );
      }

      // Vérification du rôle
      if (destination == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Votre rôle ($role) ne dispose pas encore '
              'd’un espace disponible.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // Redirection
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => destination!,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Connexion impossible. Vérifiez vos identifiants.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // ==========================================
  // LIBÉRATION DES CONTRÔLEURS
  // ==========================================
  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ==========================================
  // INTERFACE DE CONNEXION
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              elevation: 4,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 38,
                        backgroundColor: Color(0xFFE0F2EA),
                        child: Icon(
                          Icons.local_hospital,
                          size: 42,
                          color: Color(0xFF087F5B),
                        ),
                      ),

                      const SizedBox(height: 18),

                      const Text(
                        'SiraSanté',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF087F5B),
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Système de gestion du CSCOM Benkadi',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),

                      const SizedBox(height: 30),

                      // IDENTIFIANT
                      TextFormField(
                        controller: _usernameController,
                        decoration: const InputDecoration(
                          labelText: 'Identifiant',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Veuillez saisir votre identifiant.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 18),

                      // MOT DE PASSE
                      TextFormField(
                        controller: _passwordController,
                        obscureText: masquerMotDePasse,
                        decoration: InputDecoration(
                          labelText: 'Mot de passe',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                masquerMotDePasse = !masquerMotDePasse;
                              });
                            },
                            icon: Icon(
                              masquerMotDePasse
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez saisir votre mot de passe.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 25),

                      // BOUTON DE CONNEXION
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: chargement ? null : connecter,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF087F5B),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: chargement
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : const Text(
                                  'Se connecter',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
