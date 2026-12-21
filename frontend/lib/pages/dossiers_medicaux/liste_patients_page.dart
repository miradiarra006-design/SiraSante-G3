import 'package:flutter/material.dart';

import '../../services/utilisateur_service.dart';
import '../consultations/consultations_page.dart';
import 'detail_dossier_page.dart';

class ListePatientsPage extends StatefulWidget {
  final UtilisateurService service;

  const ListePatientsPage({
    super.key,
    required this.service,
  });

  @override
  State<ListePatientsPage> createState() => _ListePatientsPageState();
}

class _ListePatientsPageState extends State<ListePatientsPage> {
  final TextEditingController rechercheController =
      TextEditingController();

  final Color vertMedical = const Color(0xFF087F5B);

  List<Map<String, dynamic>> patients = [];

  bool chargement = true;
  String? erreur;

  @override
  void initState() {
    super.initState();
    chargerPatients();
  }

  Future<void> chargerPatients() async {
    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final resultats = await widget.service.obtenirPatients();

      if (!mounted) return;

      setState(() {
        patients = resultats.map((patient) {
          final sexe = patient['sexe']?.toString();

          return {
            ...Map<String, dynamic>.from(patient),
            'numero': patient['numero_dossier'] ?? '',
            'sexe': sexe == 'F'
                ? 'Féminin'
                : sexe == 'M'
                    ? 'Masculin'
                    : 'Non renseigné',
            'age': patient['age'] ?? 'Non renseigné',
            'telephone': patient['telephone'] ?? 'Non renseigné',
          };
        }).toList();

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

  Future<void> _ouvrirConsultations() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ConsultationsPage(service: widget.service),
      ),
    );
  }

  List<Map<String, dynamic>> get patientsFiltres {
    final recherche = rechercheController.text.toLowerCase().trim();

    if (recherche.isEmpty) {
      return patients;
    }

    return patients.where((patient) {
      final nomComplet =
          '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}'
              .toLowerCase();

      final numero =
          patient['numero']?.toString().toLowerCase() ?? '';

      return nomComplet.contains(recherche) ||
          numero.contains(recherche);
    }).toList();
  }

  @override
  void dispose() {
    rechercheController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: vertMedical,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.local_hospital,
                        color: Colors.white,
                        size: 32,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'SiraSanté',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),
                  const Text(
                    'Dossiers médicaux',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Rechercher et consulter les dossiers des patients',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _ouvrirConsultations,
                    icon: const Icon(Icons.medical_services_outlined),
                    label: const Text('Nouvelle consultation'),
                  ),
                ],
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 25,
                            backgroundColor: const Color(0xFFE0F2EA),
                            child: Icon(
                              Icons.people_alt_outlined,
                              color: vertMedical,
                              size: 27,
                            ),
                          ),
                          const SizedBox(width: 15),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Patients enregistrés',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${patients.length}',
                                style: TextStyle(
                                  color: vertMedical,
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),

                    const Text(
                      'Rechercher un patient',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: rechercheController,
                      onChanged: (value) {
                        setState(() {});
                      },
                      decoration: InputDecoration(
                        hintText: 'Nom ou numéro de dossier...',
                        prefixIcon: Icon(
                          Icons.search,
                          color: vertMedical,
                        ),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            rechercheController.clear();
                            setState(() {});
                          },
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Liste des patients',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${patientsFiltres.length} résultat(s)',
                          style: TextStyle(
                            color: vertMedical,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    Expanded(
                      child: construireListe(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget construireListe() {
    if (chargement) {
      return Center(
        child: CircularProgressIndicator(
          color: vertMedical,
        ),
      );
    }

    if (erreur != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 50,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            const Text('Impossible de charger les patients.'),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: chargerPatients,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    if (patientsFiltres.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 55,
              color: Colors.grey,
            ),
            SizedBox(height: 12),
            Text(
              'Aucun patient trouvé.',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: chargerPatients,
      child: ListView.builder(
        itemCount: patientsFiltres.length,
        itemBuilder: (context, index) {
          final patient = patientsFiltres[index];

          return CartePatient(
            patient: patient,
            vertMedical: vertMedical,
          );
        },
      ),
    );
  }
}

class CartePatient extends StatelessWidget {
  final Map<String, dynamic> patient;
  final Color vertMedical;

  const CartePatient({
    super.key,
    required this.patient,
    required this.vertMedical,
  });

  String _dateDerniereConsultation(Object? valeur) {
    final date = DateTime.tryParse(valeur?.toString() ?? '');
    if (date == null) return 'Aucune consultation enregistrée';

    final locale = date.toLocal();
    final jour = locale.day.toString().padLeft(2, '0');
    final mois = locale.month.toString().padLeft(2, '0');
    return 'Dernière consultation : $jour/$mois/${locale.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFFE8EEEA),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: const Color(0xFFE0F2EA),
                child: Icon(
                  Icons.person_outline,
                  color: vertMedical,
                  size: 27,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      patient['numero']?.toString() ?? '',
                      style: TextStyle(
                        color: vertMedical,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Divider(height: 25),

          Row(
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 17,
                color: Colors.grey,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _dateDerniereConsultation(
                    patient['date_derniere_consultation'],
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              const Icon(
                Icons.cake_outlined,
                size: 17,
                color: Colors.grey,
              ),
              const SizedBox(width: 7),
              Text('${patient['age']} ans'),
              const SizedBox(width: 20),
              const Icon(
                Icons.person_outline,
                size: 17,
                color: Colors.grey,
              ),
              const SizedBox(width: 7),
              Text(patient['sexe']?.toString() ?? ''),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              const Icon(
                Icons.phone_outlined,
                size: 17,
                color: Colors.grey,
              ),
              const SizedBox(width: 7),
              Text(patient['telephone']?.toString() ?? ''),
            ],
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DetailDossierPage(
                      patient: patient,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('Consulter le dossier'),
              style: OutlinedButton.styleFrom(
                foregroundColor: vertMedical,
                side: BorderSide(color: vertMedical),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
