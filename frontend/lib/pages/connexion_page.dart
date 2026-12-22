import 'package:flutter/material.dart';
import '../services/utilisateur_service.dart';
import '../widgets/app_shell.dart';
import 'dossiers_medicaux/liste_patients_page.dart';
import 'tableau_bord_page.dart';

/// Chemin de la photo du CSCOM (à déclarer dans pubspec.yaml).
const String _cheminPhotoCscom = 'assets/images/cscom_benkadi.jpeg';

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
  bool _seSouvenir = true;
  String _langue = 'Français';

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

  void _afficherMessage(String message, {bool erreur = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              erreur ? const Color(0xFFC0392B) : AppColors.bleu,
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
        destination = TableauBordPage(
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
      _afficherMessage(e.toString());
    }
  }

  // ---------------------------------------------------------------------------
  // Décoration des champs
  // ---------------------------------------------------------------------------

  InputDecoration _decorationChamp({
    required String hint,
    Widget? suffixIcon,
  }) {
    OutlineInputBorder bordure(Color couleur, [double largeur = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: couleur, width: largeur),
      );
    }

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF94A3B8),
        fontSize: 14,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 17,
      ),
      border: bordure(AppColors.bordure),
      enabledBorder: bordure(AppColors.bordure),
      focusedBorder: bordure(AppColors.bleuMoyen, 1.6),
      errorBorder: bordure(const Color(0xFFD9534F)),
      focusedErrorBorder: bordure(const Color(0xFFD9534F), 1.6),
    );
  }

  Widget _etiquetteChamp(IconData icone, String texte) {
    return Row(
      children: [
        Icon(icone, size: 20, color: AppColors.bleu),
        const SizedBox(width: 10),
        Text(
          texte,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.bleu,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Panneau gauche (présentation)
  // ---------------------------------------------------------------------------

  Widget _ligneAtout(IconData icone, String texte) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Icon(icone, color: AppColors.jaune, size: 22),
          const SizedBox(width: 16),
          Text(
            texte,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _panneauGauche() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B3C8A), Color(0xFF082B63)],
        ),
      ),
      child: Stack(
        children: [
          // Photo du CSCOM en bas
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 330,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black],
                stops: [0.0, 0.35],
              ).createShader(rect),
              child: Image.asset(
                _cheminPhotoCscom,
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
          // Voile sombre en bas pour la lisibilité du pied de page
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 70,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    const Color(0xFF082B63).withValues(alpha: 0.95),
                  ],
                ),
              ),
            ),
          ),
          // Contenu
          Positioned.fill(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(60, 50, 40, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const _LogoConnexion(size: 74),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: const TextSpan(
                                style: TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w800,
                                ),
                                children: [
                                  TextSpan(
                                    text: 'Sira',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  TextSpan(
                                    text: 'Santé',
                                    style: TextStyle(color: AppColors.jaune),
                                  ),
                                ],
                              ),
                            ),
                            const Text(
                              'CSCOM Benkadi',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 34),
                    Container(
                      width: 62,
                      height: 2.5,
                      color: AppColors.jaune,
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Une santé de qualité pour tous',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 34),
                    _ligneAtout(Icons.people_alt_rounded, 'Gestion des patients'),
                    _ligneAtout(Icons.security_rounded, 'Sécurité des données'),
                    _ligneAtout(Icons.settings_rounded, 'Accès selon les rôles'),
                    _ligneAtout(Icons.bar_chart_rounded, 'Suivi et reporting'),
                    const Spacer(),
                    const Row(
                      children: [
                        Icon(Icons.school_rounded,
                            color: Colors.white, size: 22),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'ITMA Bamako – Licence 3 Génie Logiciel',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Carte de connexion (panneau droit)
  // ---------------------------------------------------------------------------

  Widget _construireCarte() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 500),
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordure),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF123B68).withValues(alpha: 0.08),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 62,
                height: 62,
                decoration: const BoxDecoration(
                  color: AppColors.bleuClair,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.bleu,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Connexion',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.bleu,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Veuillez vous connecter pour accéder à votre espace.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.texteSecondaire,
              ),
            ),
            const SizedBox(height: 28),

            // Identifiant
            _etiquetteChamp(Icons.person_rounded, 'Identifiant'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _usernameController,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              decoration: _decorationChamp(hint: 'Entrez votre identifiant'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "L'identifiant est obligatoire.";
                }
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Mot de passe
            _etiquetteChamp(Icons.lock_rounded, 'Mot de passe'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _passwordController,
              obscureText: !_motDePasseVisible,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) {
                if (!_chargement) _seConnecter();
              },
              decoration: _decorationChamp(
                hint: 'Entrez votre mot de passe',
                suffixIcon: IconButton(
                  tooltip: _motDePasseVisible
                      ? 'Masquer le mot de passe'
                      : 'Afficher le mot de passe',
                  onPressed: () {
                    setState(() => _motDePasseVisible = !_motDePasseVisible);
                  },
                  icon: Icon(
                    _motDePasseVisible
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppColors.bleu,
                    size: 21,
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
            const SizedBox(height: 14),

            // Se souvenir de moi / mot de passe oublié
            Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: _seSouvenir,
                    activeColor: AppColors.bleu,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    onChanged: (v) => setState(() => _seSouvenir = v ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'Se souvenir de moi',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.texte,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => _afficherMessage(
                    'Contactez l\'administrateur pour réinitialiser votre mot de passe.',
                    erreur: false,
                  ),
                  child: const Text(
                    'Mot de passe oublié ?',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.bleuMoyen,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.bleuMoyen,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Bouton
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _chargement ? null : _seConnecter,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0B3C8A),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      const Color(0xFF0B3C8A).withValues(alpha: 0.6),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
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
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.login_rounded, size: 20),
                          SizedBox(width: 10),
                          Text(
                            'Se connecter',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 22),

            // Séparateur "Ou"
            Row(
              children: const [
                Expanded(child: Divider(color: AppColors.bordure)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    'Ou',
                    style: TextStyle(
                      color: AppColors.texteSecondaire,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Expanded(child: Divider(color: AppColors.bordure)),
              ],
            ),
            const SizedBox(height: 18),

            // Langue
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.bleuClair,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.language_rounded,
                    color: AppColors.bleu,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Langue',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.bleu,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _langue,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.bleu,
                    ),
                    decoration: _decorationChamp(hint: '').copyWith(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.texte,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Français',
                        child: Text('Français'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _langue = v);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _panneauDroit({required bool mobile}) {
    return Container(
      color: AppColors.fond,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(mobile ? 16 : 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (mobile) ...[
                  const _LogoConnexion(
                    size: 64,
                    couleurCoeur: AppColors.bleu,
                    couleurAccent: AppColors.jaune,
                  ),
                  const SizedBox(height: 8),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                      children: [
                        TextSpan(
                          text: 'Sira',
                          style: TextStyle(color: AppColors.bleu),
                        ),
                        TextSpan(
                          text: 'Santé',
                          style: TextStyle(color: AppColors.jaune),
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'CSCOM Benkadi',
                    style: TextStyle(color: AppColors.texteSecondaire),
                  ),
                  const SizedBox(height: 20),
                ],
                _construireCarte(),
                const SizedBox(height: 28),
                const Text(
                  'SiraSanté – CSCOM Benkadi   |   ITMA Bamako   |   Version 1.0',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.texteSecondaire,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, contraintes) {
          final mobile = contraintes.maxWidth < 900;

          if (mobile) {
            return _panneauDroit(mobile: true);
          }

          return Row(
            children: [
              Expanded(flex: 43, child: _panneauGauche()),
              Expanded(flex: 57, child: _panneauDroit(mobile: false)),
            ],
          );
        },
      ),
    );
  }
}

/// Logo de la page de connexion : cœur, silhouette et croix médicale.
class _LogoConnexion extends StatelessWidget {
  final double size;
  final Color couleurCoeur;
  final Color couleurAccent;

  const _LogoConnexion({
    required this.size,
    this.couleurCoeur = Colors.white,
    this.couleurAccent = AppColors.jaune,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.favorite_border_rounded,
            size: size,
            color: couleurCoeur,
          ),
          Positioned(
            bottom: size * 0.20,
            child: Icon(
              Icons.person_rounded,
              size: size * 0.46,
              color: couleurCoeur,
            ),
          ),
          Positioned(
            top: size * 0.02,
            right: size * 0.22,
            child: Icon(
              Icons.add_rounded,
              size: size * 0.30,
              color: couleurAccent,
            ),
          ),
        ],
      ),
    );
  }
}