import 'package:flutter/material.dart';

import '../../services/utilisateur_service.dart';
import '../../services/pharmacie_service.dart';

class DelivrancesPage extends StatefulWidget {
  final UtilisateurService service;

  const DelivrancesPage({
    super.key,
    required this.service,
  });

  @override
  State<DelivrancesPage> createState() => _DelivrancesPageState();
}

class _LigneSaisie {
  int? medicamentId;
  final TextEditingController quantiteController =
      TextEditingController();

  void dispose() {
    quantiteController.dispose();
  }
}

class _DelivrancesPageState extends State<DelivrancesPage> {
  static const Color bleu = Color(0xFF123B68);

  late final PharmacieService pharmacieService;

  List<dynamic> patients = [];
  List<dynamic> stocks = [];
  List<dynamic> delivrances = [];
  List<dynamic> prescriptions = [];

  final List<_LigneSaisie> lignes = [
    _LigneSaisie(),
  ];

  final TextEditingController rechercheController =
      TextEditingController();

  final TextEditingController observationController =
      TextEditingController();

  int? patientId;
  int? prescriptionId;

  bool chargement = true;
  bool enregistrement = false;
  String? erreur;

  @override
  void initState() {
    super.initState();
    pharmacieService = PharmacieService(widget.service);
    chargerDonnees();
  }

  @override
  void dispose() {
    rechercheController.dispose();
    observationController.dispose();

    for (final ligne in lignes) {
      ligne.dispose();
    }

    super.dispose();
  }

  Future<void> chargerDonnees() async {
    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final resultats = await Future.wait([
        widget.service.obtenirPatients(),
        pharmacieService.obtenirStock(),
        pharmacieService.obtenirDelivrances(),
      ]);

      if (!mounted) return;

      setState(() {
        patients = resultats[0];
        stocks = resultats[1];
        delivrances = resultats[2];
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

  List<dynamic> get patientsFiltres {
    final recherche =
        rechercheController.text.trim().toLowerCase();

    if (recherche.isEmpty) return patients;

    return patients.where((patient) {
      final nom =
          '${patient['nom'] ?? ''} ${patient['prenom'] ?? ''}'
              .toLowerCase();

      final telephone =
          (patient['telephone'] ?? '').toString();

      final dossier =
          (patient['numero_dossier'] ?? '').toString();

      return nom.contains(recherche) ||
          telephone.contains(recherche) ||
          dossier.toLowerCase().contains(recherche);
    }).toList();
  }

  List<dynamic> get stocksDisponibles {
    return stocks.where((stock) {
      final quantite =
          int.tryParse(stock['quantite'].toString()) ?? 0;

      return quantite > 0;
    }).toList();
  }

  Future<void> selectionnerPatient(
    Map<String, dynamic> patient,
  ) async {
    setState(() {
      patientId = patient['id'];
      prescriptionId = null;
      prescriptions = [];
    });

    try {
      final dossier =
          await widget.service.obtenirDossierMedical(
        patient['id'],
      );

      final resultat = <dynamic>[];

      for (final visite in dossier['visites'] ?? []) {
        final consultation = visite['consultation'];

        if (consultation == null) continue;

        for (final prescription
            in consultation['prescriptions'] ?? []) {
          resultat.add(prescription);
        }
      }

      if (!mounted) return;

      setState(() {
        prescriptions = resultat;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Impossible de charger les prescriptions : $e',
          ),
        ),
      );
    }
  }

  void ajouterLigne() {
    setState(() {
      lignes.add(_LigneSaisie());
    });
  }

  void supprimerLigne(int index) {
    if (lignes.length == 1) return;

    setState(() {
      lignes[index].dispose();
      lignes.removeAt(index);
    });
  }

  Future<void> enregistrer() async {
    if (patientId == null) {
      afficherMessage('Veuillez sélectionner un patient.');
      return;
    }

    if (lignes.isEmpty) {
      afficherMessage('Ajoutez au moins un médicament.');
      return;
    }

    final lignesDonnees = <Map<String, dynamic>>[];
    final medicamentsSelectionnes = <int>{};

    for (final ligne in lignes) {
      final medicamentId = ligne.medicamentId;
      final quantite =
          int.tryParse(ligne.quantiteController.text.trim());

      if (medicamentId == null ||
          quantite == null ||
          quantite <= 0) {
        afficherMessage(
          'Vérifiez les médicaments et les quantités.',
        );
        return;
      }

      if (!medicamentsSelectionnes.add(medicamentId)) {
        afficherMessage(
          "Un médicament ne peut apparaître qu'une seule fois.",
        );
        return;
      }

      final stock = stocks.firstWhere(
        (element) => element['medicament'] == medicamentId,
      );

      final disponible =
          int.tryParse(stock['quantite'].toString()) ?? 0;

      if (quantite > disponible) {
        afficherMessage(
          'Stock insuffisant pour ${stock['medicament_nom']}. '
          'Disponible : $disponible.',
        );
        return;
      }

      lignesDonnees.add({
        'medicament': medicamentId,
        'quantite': quantite,
      });
    }

    setState(() {
      enregistrement = true;
    });

    try {
      final donnees = {
        'patient': patientId,
        'prescription': prescriptionId,
        'lignes': lignesDonnees,
        'observation': observationController.text.trim(),
      };

      final resultat =
          await pharmacieService.enregistrerDelivrance(donnees);

      if (!mounted) return;

      final numero = resultat['numero'] ?? '';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Délivrance $numero enregistrée avec succès.'),
          backgroundColor: Colors.green,
        ),
      );

      for (final ligne in lignes) {
        ligne.dispose();
      }

      setState(() {
        lignes
          ..clear()
          ..add(_LigneSaisie());

        patientId = null;
        prescriptionId = null;
        prescriptions = [];

        rechercheController.clear();
        observationController.clear();
      });

      await chargerDonnees();
    } catch (e) {
      afficherMessage(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          enregistrement = false;
        });
      }
    }
  }

  void afficherMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget construireTitre(String titre, IconData icone) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 20),
      child: Row(
        children: [
          Icon(icone, color: bleu),
          const SizedBox(width: 8),
          Text(
            titre,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: bleu,
            ),
          ),
        ],
      ),
    );
  }

  Widget construireFormulaire() {
    final patientSelectionne = patients.where(
      (p) => p['id'] == patientId,
    );

    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            construireTitre(
              'Patient',
              Icons.person,
            ),

            TextField(
              controller: rechercheController,
              decoration: const InputDecoration(
                labelText: 'Rechercher un patient',
                hintText: 'Nom, téléphone ou numéro de dossier',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),

            const SizedBox(height: 8),

            if (patientSelectionne.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  child: Icon(Icons.person),
                ),
                title: Text(
                  '${patientSelectionne.first['nom']} '
                  '${patientSelectionne.first['prenom']}',
                ),
                subtitle: Text(
                  patientSelectionne.first['numero_dossier']
                      .toString(),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    setState(() {
                      patientId = null;
                      prescriptionId = null;
                      prescriptions = [];
                    });
                  },
                ),
              )
            else
              Container(
                constraints: const BoxConstraints(maxHeight: 180),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: patientsFiltres.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('Aucun patient trouvé.'),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: patientsFiltres.length,
                        itemBuilder: (context, index) {
                          final patient =
                              patientsFiltres[index];

                          return ListTile(
                            dense: true,
                            title: Text(
                              '${patient['nom']} ${patient['prenom']}',
                            ),
                            subtitle: Text(
                              '${patient['numero_dossier']} · '
                              '${patient['telephone']}',
                            ),
                            onTap: () =>
                                selectionnerPatient(patient),
                          );
                        },
                      ),
              ),

            construireTitre(
              'Prescription (facultative)',
              Icons.description,
            ),

            DropdownButtonFormField<int>(
              initialValue: prescriptionId,
              isExpanded: true,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Choisir une prescription',
              ),
              hint: const Text('Aucune prescription'),
              items: prescriptions.map((prescription) {
                return DropdownMenuItem<int>(
                  value: prescription['id'],
                  child: Text(
                    'Prescription #${prescription['id']}',
                  ),
                );
              }).toList(),
              onChanged: patientId == null
                  ? null
                  : (value) {
                      setState(() {
                        prescriptionId = value;
                      });
                    },
            ),

            construireTitre(
              'Médicaments à délivrer',
              Icons.medication,
            ),

            if (stocksDisponibles.isEmpty)
              const Text(
                'Aucun médicament disponible en stock.',
                style: TextStyle(color: Colors.red),
              ),

            ...List.generate(lignes.length, (index) {
              final ligne = lignes[index];

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: ligne.medicamentId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Médicament ${index + 1}',
                        border: const OutlineInputBorder(),
                      ),
                      items: stocksDisponibles.map((stock) {
                        final id = stock['medicament'] as int;

                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text(
                            '${stock['medicament_nom']} '
                            '(Stock : ${stock['quantite']})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          ligne.medicamentId = value;
                        });
                      },
                    ),

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: ligne.quantiteController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Quantité',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => supprimerLigne(index),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

            OutlinedButton.icon(
              onPressed: stocksDisponibles.isEmpty
                  ? null
                  : ajouterLigne,
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un médicament'),
            ),

            construireTitre(
              'Observation',
              Icons.notes,
            ),

            TextField(
              controller: observationController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Observation facultative...',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: enregistrement ? null : enregistrer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: bleu,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(15),
                ),
                icon: enregistrement
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle),
                label: Text(
                  enregistrement
                      ? 'Enregistrement...'
                      : 'Enregistrer la délivrance',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget construireHistorique() {
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            construireTitre(
              'Historique des délivrances',
              Icons.history,
            ),

            if (delivrances.isEmpty)
              const Text('Aucune délivrance enregistrée.'),

            ...delivrances.map((delivrance) {
              return ExpansionTile(
                leading: const Icon(
                  Icons.medical_services,
                  color: bleu,
                ),
                title: Text(
                  delivrance['numero']?.toString() ?? 'Délivrance',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  '${delivrance['patient_nom'] ?? ''} '
                  '${delivrance['patient_prenom'] ?? ''}',
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dossier : '
                          '${delivrance['numero_dossier'] ?? '-'}',
                        ),

                        const SizedBox(height: 8),

                        ...(delivrance['lignes_detail'] ?? [])
                            .map<Widget>((ligne) {
                          return ListTile(
                            dense: true,
                            title: Text(
                              ligne['medicament_nom']?.toString() ??
                                  'Médicament',
                            ),
                            subtitle: Text(
                              'Quantité : ${ligne['quantite']}',
                            ),
                            trailing: const Icon(
                              Icons.inventory_2_outlined,
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (chargement) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (erreur != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(erreur!),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: chargerDonnees,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: chargerDonnees,
      child: ListView(
        children: [
          construireFormulaire(),
          construireHistorique(),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}
