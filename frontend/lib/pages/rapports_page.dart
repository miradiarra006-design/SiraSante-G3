import 'dart:html' as html;

import 'package:flutter/material.dart';

import '../services/activite_service.dart';
import '../services/utilisateur_service.dart';

class RapportsPage extends StatefulWidget {
  final UtilisateurService service;

  const RapportsPage({super.key, required this.service});

  @override
  State<RapportsPage> createState() => _RapportsPageState();
}

class _RapportsPageState extends State<RapportsPage> {
  late final ActiviteService _activiteService;

  late int _moisSelectionne;
  late int _anneeSelectionnee;

  String _typeRapport = 'MENSUEL';

  bool _chargement = false;

  static const List<String> _mois = [
    'Janvier',
    'Février',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Août',
    'Septembre',
    'Octobre',
    'Novembre',
    'Décembre',
  ];

  @override
  void initState() {
    super.initState();

    _activiteService = ActiviteService(widget.service);

    final maintenant = DateTime.now();

    _moisSelectionne = maintenant.month;
    _anneeSelectionnee = maintenant.year;
  }

  Future<void> _genererRapport() async {
    if (_chargement) return;

    setState(() => _chargement = true);

    try {
      late final List<int> pdf;
      late final String nomFichier;

      if (_typeRapport == 'MENSUEL') {
        pdf = await _activiteService.genererRapportFinancier(
          _moisSelectionne,
          _anneeSelectionnee,
        );

        nomFichier =
            'rapport_financier_${_moisSelectionne.toString().padLeft(2, '0')}_$_anneeSelectionnee.pdf';
      } else {
        pdf = await _activiteService.genererRapportFinancierAnnuel(
          _anneeSelectionnee,
        );

        nomFichier = 'rapport_financier_annuel_$_anneeSelectionnee.pdf';
      }

      if (!mounted) return;

      final blob = html.Blob([pdf], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);

      final lien = html.AnchorElement(href: url)
        ..download = nomFichier
        ..style.display = 'none';

      html.document.body?.children.add(lien);
      lien.click();
      lien.remove();

      html.Url.revokeObjectUrl(url);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _typeRapport == 'MENSUEL'
                ? 'Le rapport mensuel a été généré avec succès.'
                : 'Le rapport annuel a été généré avec succès.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } on ErreurActivite catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Une erreur est survenue lors de la génération.'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _chargement = false);
      }
    }
  }

  Widget _construireCarte({
    required String titre,
    required Widget contenu,
    required IconData icone,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCE5EF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, color: const Color(0xFF123B68)),
              const SizedBox(width: 10),
              Text(
                titre,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF123B68),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          contenu,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final annees = List.generate(
      11,
      (index) => DateTime.now().year - 5 + index,
    );

    return Container(
      color: const Color(0xFFF4F8FC),
      padding: const EdgeInsets.all(24),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rapports financiers',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0B2442),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Générez et téléchargez les rapports financiers du CSCOM Benkadi.',
              style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 28),

            _construireCarte(
              titre: 'Période du rapport',
              icone: Icons.calendar_month_rounded,
              contenu: Column(
                children: [
                  DropdownButtonFormField<String>(
                    value: _typeRapport,
                    decoration: const InputDecoration(
                      labelText: 'Type de rapport',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.insert_chart_outlined),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'MENSUEL',
                        child: Text('Rapport mensuel'),
                      ),
                      DropdownMenuItem(
                        value: 'ANNUEL',
                        child: Text('Rapport annuel'),
                      ),
                    ],
                    onChanged: _chargement
                        ? null
                        : (valeur) {
                            if (valeur != null) {
                              setState(() => _typeRapport = valeur);
                            }
                          },
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, contraintes) {
                      final annee = DropdownButtonFormField<int>(
                        value: _anneeSelectionnee,
                        decoration: const InputDecoration(
                          labelText: 'Année',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.date_range),
                        ),
                        items: annees.map((annee) {
                          return DropdownMenuItem(
                            value: annee,
                            child: Text(annee.toString()),
                          );
                        }).toList(),
                        onChanged: _chargement
                            ? null
                            : (valeur) {
                                if (valeur != null) {
                                  setState(() => _anneeSelectionnee = valeur);
                                }
                              },
                      );

                      final mois = DropdownButtonFormField<int>(
                        value: _moisSelectionne,
                        decoration: const InputDecoration(
                          labelText: 'Mois',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.calendar_today),
                        ),
                        items: List.generate(
                          12,
                          (index) => DropdownMenuItem(
                            value: index + 1,
                            child: Text(_mois[index]),
                          ),
                        ),
                        onChanged: _chargement
                            ? null
                            : (valeur) {
                                if (valeur != null) {
                                  setState(() => _moisSelectionne = valeur);
                                }
                              },
                      );

                      if (_typeRapport == 'ANNUEL') {
                        return annee;
                      }

                      if (contraintes.maxWidth < 550) {
                        return Column(
                          children: [mois, const SizedBox(height: 16), annee],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: mois),
                          const SizedBox(width: 16),
                          Expanded(child: annee),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            _construireCarte(
              titre: 'Document à générer',
              icone: Icons.picture_as_pdf_rounded,
              contenu: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.picture_as_pdf,
                        size: 42,
                        color: Color(0xFFD64545),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _typeRapport == 'MENSUEL'
                                  ? 'Rapport financier mensuel'
                                  : 'Rapport financier annuel',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _typeRapport == 'MENSUEL'
                                  ? 'PDF • Entrées • Sorties • Paiements • Tickets'
                                  : 'PDF • Bilan annuel • Récapitulatif des 12 mois • Tickets',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _chargement ? null : _genererRapport,
                      icon: _chargement
                          ? const SizedBox(
                              height: 19,
                              width: 19,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.download_rounded),
                      label: Text(
                        _chargement
                            ? 'Génération en cours...'
                            : 'Générer le rapport PDF',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF123B68),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.blueGrey,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFE5F1FC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFF123B68)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _typeRapport == 'MENSUEL'
                          ? 'Le rapport présente les opérations de caisse du mois sélectionné.'
                          : 'Le rapport présente les opérations de caisse de janvier à décembre pour l’année sélectionnée.',
                      style: const TextStyle(
                        color: Color(0xFF123B68),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
