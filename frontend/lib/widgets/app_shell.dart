import 'package:flutter/material.dart';

/// Palette de couleurs commune à l'application SiraSanté.
class AppColors {
  AppColors._();

  static const Color bleuFonce = Color(0xFF0B2442);
  static const Color bleu = Color(0xFF123B68);
  static const Color bleuMoyen = Color(0xFF2F6FA8);
  static const Color bleuClair = Color(0xFFE5F1FC);
  static const Color fond = Color(0xFFF4F8FC);
  static const Color jaune = Color(0xFFE9B84C);
  static const Color bordure = Color(0xFFDCE5EF);
  static const Color texte = Color(0xFF1B2A3A);
  static const Color texteSecondaire = Color(0xFF64748B);
}

class AppMenuItem {
  final String label;
  final IconData icon;

  const AppMenuItem(this.label, this.icon);
}

/// Menu de navigation de l'agent d'accueil (sans l'option Pharmacie).
const List<AppMenuItem> menuAgent = <AppMenuItem>[
  AppMenuItem('Accueil', Icons.home_rounded),
  AppMenuItem('Patients', Icons.people_alt_rounded),
];

/// Menu de navigation correspondant au rôle connecté.
List<AppMenuItem> menuPourRole(String role) {
  final roleNormalise = role.trim().toLowerCase();

  if (roleNormalise == 'administrateur' || roleNormalise == 'admin') {
    return const <AppMenuItem>[
      AppMenuItem('Accueil', Icons.home_rounded),
      AppMenuItem('Utilisateurs', Icons.manage_accounts_rounded),
      AppMenuItem('Rapports', Icons.bar_chart_rounded),
      AppMenuItem('Paramètres', Icons.settings_rounded),
    ];
  }

  if (roleNormalise == 'caissier') {
    return const <AppMenuItem>[
      AppMenuItem('Accueil', Icons.home_rounded),
      AppMenuItem('Patients', Icons.people_alt_rounded),
      AppMenuItem('Caisse', Icons.point_of_sale_rounded),
      AppMenuItem('Rapports', Icons.bar_chart_rounded),
      AppMenuItem('Paramètres', Icons.settings_rounded),
    ];
  }

  return menuAgent;
}

/// Logo SiraSanté : un cœur entourant deux silhouettes.
class SiraSanteLogo extends StatelessWidget {
  final double size;
  final Color heartColor;
  final Color silhouetteColor;

  const SiraSanteLogo({
    super.key,
    this.size = 42,
    this.heartColor = Colors.white,
    this.silhouetteColor = AppColors.bleu,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.favorite_rounded, size: size, color: heartColor),
          Positioned(
            bottom: size * 0.18,
            child: Icon(
              Icons.people_alt_rounded,
              size: size * 0.40,
              color: silhouetteColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Boîte de dialogue de confirmation avant la déconnexion.
Future<bool> confirmerDeconnexion(BuildContext context) async {
  final resultat = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Se déconnecter ?'),
      content: const Text('Voulez-vous vraiment quitter votre session ?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.bleu,
            foregroundColor: Colors.white,
          ),
          child: const Text('Se déconnecter'),
        ),
      ],
    ),
  );
  return resultat ?? false;
}

/// Structure commune : barre latérale fixe (ou tiroir sur mobile) + barre
/// supérieure avec fil d'Ariane + contenu de la page.
class AppShell extends StatefulWidget {
  final Widget child;
  final String username;
  final String role;
  final int activeIndex;
  final String breadcrumb;
  final ValueChanged<int> onMenuSelected;
  final VoidCallback onDeconnexion;
  final List<AppMenuItem>? items;

  const AppShell({
    super.key,
    required this.child,
    required this.username,
    this.role = "Agent d'accueil",
    required this.activeIndex,
    required this.breadcrumb,
    required this.onMenuSelected,
    required this.onDeconnexion,
    this.items,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _sidebarVisible = true;

  Future<void> _surSelectionMenu(int index) async {
    final scaffold = _scaffoldKey.currentState;

    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      await Future<void>.delayed(const Duration(milliseconds: 260));
    }

    if (!mounted) return;
    widget.onMenuSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items ?? menuAgent;

    return LayoutBuilder(
      builder: (context, contraintes) {
        final mobile = contraintes.maxWidth < 900;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppColors.fond,
          drawer: mobile
              ? Drawer(
                  width: 280,
                  child: _BarreLaterale(
                    username: widget.username,
                    role: widget.role,
                    activeIndex: widget.activeIndex,
                    items: items,
                    onMenuSelected: _surSelectionMenu,
                    onDeconnexion: widget.onDeconnexion,
                    width: 280,
                  ),
                )
              : null,
          body: Row(
            children: [
              if (!mobile && _sidebarVisible)
                _BarreLaterale(
                  username: widget.username,
                  role: widget.role,
                  activeIndex: widget.activeIndex,
                  items: items,
                  onMenuSelected: _surSelectionMenu,
                  onDeconnexion: widget.onDeconnexion,
                  width: 250,
                ),
              Expanded(
                child: Column(
                  children: [
                    _BarreSuperieure(
                      breadcrumb: widget.breadcrumb,
                      mobile: mobile,
                      onMenu: () {
                        if (mobile) {
                          _scaffoldKey.currentState?.openDrawer();
                        } else {
                          setState(() => _sidebarVisible = !_sidebarVisible);
                        }
                      },
                    ),
                    Expanded(child: widget.child),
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

class _BarreLaterale extends StatelessWidget {
  final String username;
  final String role;
  final int activeIndex;
  final List<AppMenuItem> items;
  final ValueChanged<int> onMenuSelected;
  final VoidCallback onDeconnexion;
  final double width;

  const _BarreLaterale({
    required this.username,
    required this.role,
    required this.activeIndex,
    required this.items,
    required this.onMenuSelected,
    required this.onDeconnexion,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    final nomAffiche = username.trim().isEmpty
        ? 'Utilisateur'
        : username.trim();
    final initiale = nomAffiche.substring(0, 1).toUpperCase();

    return Container(
      width: width,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF143F6E), Color(0xFF0B2442)],
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  const SiraSanteLogo(size: 46),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'SiraSanté',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'CSCOM Benkadi',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0xFFE8EEF5),
                      child: Text(
                        initiale,
                        style: const TextStyle(
                          color: AppColors.bleu,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nomAffiche,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            role,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return _ElementMenu(
                    item: item,
                    actif: activeIndex == index,
                    onTap: () => onMenuSelected(index),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  Divider(
                    color: Colors.white.withValues(alpha: 0.15),
                    height: 1,
                  ),
                  const SizedBox(height: 6),
                  Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onDeconnexion,
                      hoverColor: Colors.white.withValues(alpha: 0.08),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.logout, color: Colors.white, size: 21),
                            SizedBox(width: 12),
                            Text(
                              'Déconnexion',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _ElementMenu extends StatelessWidget {
  final AppMenuItem item;
  final bool actif;
  final VoidCallback onTap;

  const _ElementMenu({
    required this.item,
    required this.actif,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: actif ? AppColors.jaune : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.white.withValues(alpha: 0.08),
          splashColor: Colors.white.withValues(alpha: 0.12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 21,
                  color: actif ? AppColors.bleu : Colors.white,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: actif ? AppColors.bleu : Colors.white,
                      fontSize: 14.5,
                      fontWeight: actif ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarreSuperieure extends StatelessWidget {
  final String breadcrumb;
  final bool mobile;
  final VoidCallback onMenu;

  const _BarreSuperieure({
    required this.breadcrumb,
    required this.mobile,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.bordure)),
      ),
      padding: EdgeInsets.only(left: mobile ? 6 : 10, right: 18),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Menu',
            onPressed: onMenu,
            icon: const Icon(Icons.menu_rounded, color: AppColors.bleu),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'SiraSanté - CSCOM Benkadi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.bleu,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.texteSecondaire,
                  ),
                ),
                Flexible(
                  child: Text(
                    breadcrumb,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.texte,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
