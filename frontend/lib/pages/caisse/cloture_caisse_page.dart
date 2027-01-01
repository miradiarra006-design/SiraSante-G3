import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/activite_service.dart';
import '../../services/utilisateur_service.dart';

class ClotureCaissePage extends StatefulWidget {
  final UtilisateurService service;
  final Map<String, dynamic> session;

  const ClotureCaissePage({
    super.key,
    required this.service,
    required this.session,
  });

  @override
  State<ClotureCaissePage> createState() => _ClotureCaissePageState();
}

class _ClotureCaissePageState extends State<ClotureCaissePage> {
  late final ActiviteService api = ActiviteService(widget.service);

  final montantController = TextEditingController();
  final motifController = TextEditingController();

  List<Map<String, dynamic>> mouvements = [];

  bool chargement = true;
  bool clotureEnCours = false;
  bool clotureEffectuee = false;
  String? erreur;

  static const bleu = Color(0xFF123B68);
  static const bleuFonce = Color(0xFF0B2442);
  static const fond = Color(0xFFF4F8FC);
  static const bordure = Color(0xFFDCE5EF);
  static const texteSecondaire = Color(0xFF64748B);

  int get sessionId => (widget.session['id'] as num).toInt();

  int _nombre(String cle) {
    return (widget.session[cle] as num?)?.toInt() ?? 0;
  }

  int get soldeInitial => _nombre('soldeInitial');
  int get totalEntrees => _nombre('totalEntrees');
  int get totalSorties => _nombre('totalSorties');

  int get soldeTheorique => soldeInitial + totalEntrees - totalSorties;

  int? get montantCompte => int.tryParse(montantController.text);

  int? get ecart {
    final montant = montantCompte;
    if (montant == null) return null;
    return montant - soldeTheorique;
  }

  @override
  void initState() {
    super.initState();
    chargerMouvements();
    montantController.addListener(_actualiser);
  }

  void _actualiser() {
    if (mounted) setState(() {});
  }

  Future<void> chargerMouvements() async {
    try {
      final resultat = await api.listerMouvements(sessionId);

      if (!mounted) return;

      setState(() {
        mouvements = resultat;
        chargement = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        chargement = false;
        erreur = 'Impossible de charger les mouvements : $e';
      });
    }
  }

  String _date(String? valeur) {
    if (valeur == null || valeur.isEmpty) return 'Non renseignée';

    final date = DateTime.tryParse(valeur)?.toLocal();
    if (date == null) return valeur;

    String deux(int n) => n.toString().padLeft(2, '0');

    return '${deux(date.day)}/${deux(date.month)}/${date.year} '
        'à ${deux(date.hour)}:${deux(date.minute)}';
  }

  String _fcfa(int montant) {
    return '${montant.toString()} FCFA';
  }

  Widget _section({required String titre, required Widget contenu}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: bordure),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titre,
            style: const TextStyle(
              color: bleuFonce,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 18),
          contenu,
        ],
      ),
    );
  }

  Widget _ligne(String titre, String valeur, {bool important = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(titre, style: const TextStyle(color: texteSecondaire)),
          ),
          Text(
            valeur,
            style: TextStyle(
              color: bleuFonce,
              fontWeight: important ? FontWeight.bold : FontWeight.w500,
              fontSize: important ? 16 : 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construireMouvements() {
    if (chargement) {
      return const Center(child: CircularProgressIndicator());
    }

    if (mouvements.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'Aucun mouvement enregistré pour cette session.',
          style: TextStyle(color: texteSecondaire),
        ),
      );
    }

    return Column(
      children: mouvements.map((mouvement) {
        final type = mouvement['type']?.toString() ?? 'Mouvement';
        final motif = mouvement['motif']?.toString() ?? '';
        final montant = (mouvement['montant'] as num?)?.toInt() ?? 0;
        final date = _date(mouvement['dateOperation']?.toString());

        final entree = type.toUpperCase().contains('ENTREE');

        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            entree ? Icons.arrow_downward : Icons.arrow_upward,
            color: entree ? Colors.green : Colors.red,
          ),
          title: Text(type),
          subtitle: Text('$motif\n$date'),
          isThreeLine: true,
          trailing: Text(
            _fcfa(montant),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: entree ? Colors.green : Colors.red,
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> cloturer() async {
    final montant = montantCompte;

    if (montant == null || montant < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saisissez un montant compté valide.')),
      );
      return;
    }

    final justification = motifController.text.trim();

    if (montant != soldeTheorique && justification.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez justifier la différence constatée.'),
        ),
      );
      return;
    }

    setState(() {
      clotureEnCours = true;
      erreur = null;
    });

    try {
      await api.cloturerSession(sessionId, montant, justification);

      if (!mounted) return;

      setState(() {
        clotureEffectuee = true;
        clotureEnCours = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        clotureEnCours = false;
        erreur = 'La clôture a échoué : $e';
      });
    }
  }

  @override
  void dispose() {
    montantController.removeListener(_actualiser);
    montantController.dispose();
    motifController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fond,
      appBar: AppBar(
        backgroundColor: bleuFonce,
        foregroundColor: Colors.white,
        title: const Text('Clôture de l’encaissement'),
        leading: IconButton(
          tooltip: 'Retour à l’encaissement',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Clôture de la caisse',
                  style: TextStyle(
                    color: bleuFonce,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Vérifiez les opérations et renseignez le montant '
                  'réellement présent dans la caisse.',
                  style: TextStyle(color: texteSecondaire),
                ),
                const SizedBox(height: 24),

                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: bordure),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_month, color: bleu, size: 20),
                        const SizedBox(width: 9),
                        Text(
                          'Session ouverte le ${_date(widget.session['dateOuverture']?.toString())}',
                          style: const TextStyle(
                            color: bleuFonce,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, contraintes) {
                    final horizontal = contraintes.maxWidth >= 750;

                    final carteSession = _section(
                      titre: 'Total de la session',
                      contenu: Column(
                        children: [
                          _ligne('Solde initial', _fcfa(soldeInitial)),
                          _ligne('Total des entrées', _fcfa(totalEntrees)),
                          _ligne('Total des sorties', _fcfa(totalSorties)),
                          const Divider(height: 25),
                          _ligne(
                            'Solde théorique',
                            _fcfa(soldeTheorique),
                            important: true,
                          ),
                        ],
                      ),
                    );

                    final carteMontant = _section(
                      titre: 'Montant compté',
                      contenu: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Montant réellement présent dans la caisse',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 9),
                          TextField(
                            controller: montantController,
                            enabled: !clotureEffectuee,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              hintText: 'Exemple : 15000',
                              suffixText: 'FCFA',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE5F1FC),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Écart constaté',
                                  style: TextStyle(color: texteSecondaire),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  ecart == null
                                      ? 'En attente du montant compté'
                                      : '${ecart! > 0 ? '+' : ''}${_fcfa(ecart!)}',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: ecart == null || ecart == 0
                                        ? bleuFonce
                                        : Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Justification de l’écart',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 9),
                          TextField(
                            controller: motifController,
                            enabled: !clotureEffectuee,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText:
                                  'Expliquez la différence si nécessaire...',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    );

                    if (horizontal) {
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: carteSession),
                            const SizedBox(width: 18),
                            Expanded(child: carteMontant),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        carteSession,
                        const SizedBox(height: 18),
                        carteMontant,
                      ],
                    );
                  },
                ),

                _section(
                  titre: 'Historique des mouvements',
                  contenu: _construireMouvements(),
                ),

                if (erreur != null) ...[
                  const SizedBox(height: 18),
                  Text(erreur!, style: const TextStyle(color: Colors.red)),
                ],

                const SizedBox(height: 26),

                if (clotureEffectuee)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green),
                    ),
                    child: const Text(
                      'La session a été clôturée et enregistrée avec succès.',
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                const SizedBox(height: 14),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: clotureEffectuee
                      ? FilledButton.icon(
                          onPressed: () => Navigator.pop(context, true),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Retour à l’encaissement'),
                          style: FilledButton.styleFrom(backgroundColor: bleu),
                        )
                      : FilledButton.icon(
                          onPressed: clotureEnCours ? null : cloturer,
                          icon: clotureEnCours
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.lock),
                          label: Text(
                            clotureEnCours
                                ? 'Clôture en cours...'
                                : 'Clôturer l’encaissement',
                          ),
                          style: FilledButton.styleFrom(backgroundColor: bleu),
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
