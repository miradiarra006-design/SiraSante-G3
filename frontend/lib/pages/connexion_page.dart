import 'package:flutter/material.dart';
import '../services/utilisateur_service.dart';
import '../widgets/app_shell.dart';
import 'dossiers_medicaux/liste_patients_page.dart';
import 'gestion_utilisateurs_page.dart';
import 'tableau_bord_page.dart';

class ConnexionPage extends StatefulWidget {
  final UtilisateurService? service;
  final String? username;

  const ConnexionPage({
    super.key,
    this.service,
    this.username,
  });

  @override
  State<ConnexionPage> createState() => _ConnexionPageState();
}

class _ConnexionPageState extends State<ConnexionPage> {
  late final UtilisateurService _service =
      widget.service ?? UtilisateurService();

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _chargement = false;
  bool _motDePasseVisible = false;

  @override
  void initState() {
    super.initState();
    if (widget.username != null && widget.username!.trim().isNotEmpty) {
      _usernameController.text = widget.username!.trim();
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _afficherErreur(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFFC0392B),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _seConnecter() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    setState(() => _chargement = true);

    try {
      _service.definirAuthentification(username, password);
      final profil = await _service.obtenirMonProfil();

      if (!mounted) return;

      final role = (profil['role'] ?? '').toString().trim();
      final roleNormalise = role.toLowerCase();

      Widget destination;
      if (roleNormalise == 'administrateur' || roleNormalise == 'admin') {
        destination = GestionUtilisateursPage(
          service: _service,
          username: username,
          role: role.isEmpty ? 'Administrateur' : role,
        );
      } else if (roleNormalise == 'médecin' ||
          roleNormalise == 'medecin' ||
          roleNormalise == 'sage-femme' ||
          roleNormalise == 'sage femme' ||
          roleNormalise == 'infirmier' ||
          roleNormalise == 'infirmière') {
        destination = ListePatientsPage(service: _service);
      } else {
        destination = TableauBordPage(
          service: _service,
          username: username,
          role: role.isEmpty ? "Agent d'accueil" : role,
        );
      }

      setState(() => _chargement = false);

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => destination),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _chargement = false);
      _afficherErreur(e.toString());
    }
  }

  InputDecoration _decorationChamp({
    required String label,
    required IconData icone,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.texteSecondaire),
      prefixIcon: Icon(icone, color: AppColors.bleuMoyen),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF7FAFD),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 18,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.bordure),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.bordure),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: AppColors.bleuMoyen,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFD9534F)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: Color(0xFFD9534F),
          width: 1.6,
        ),
      ),
    );
  }

  Widget _construireCarte() {
    return Container(
      width: 430,
      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 34),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: SiraSanteLogo(
                size: 64,
                heartColor: AppColors.bleu,
                silhouetteColor: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'SiraSanté',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.bleuFonce,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'CSCOM Benkadi',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.texteSecondaire,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Connexion',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.texte,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Accédez à votre espace de travail.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.texteSecondaire,
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _usernameController,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              decoration: _decorationChamp(
                label: "Nom d'utilisateur",
                icone: Icons.person_outline,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "Le nom d'utilisateur est obligatoire.";
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              obscureText: !_motDePasseVisible,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) {
                if (!_chargement) _seConnecter();
              },
              decoration: _decorationChamp(
                label: 'Mot de passe',
                icone: Icons.lock_outline,
                suffixIcon: IconButton(
                  tooltip: _motDePasseVisible
                      ? 'Masquer le mot de passe'
                      : 'Afficher le mot de passe',
                  onPressed: () {
                    setState(() {
                      _motDePasseVisible = !_motDePasseVisible;
                    });
                  },
                  icon: Icon(
                    _motDePasseVisible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.texteSecondaire,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Le mot de passe est obligatoire.';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _chargement ? null : _seConnecter,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.bleu,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.bleu.withValues(
                    alpha: 0.6,
                  ),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _chargement
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Se connecter',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF143F6E),
              Color(0xFF0B2442),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _construireCarte(),
                  const SizedBox(height: 18),
                  Text(
                    '© ${DateTime.now().year} SiraSanté — CSCOM Benkadi',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
