import 'package:flutter/material.dart';

import '../../services/utilisateur_service.dart';
import '../consultations/consultations_page.dart';
import 'detail_dossier_page.dart';

const Color _bleuFonce = Color(0xFF0B2442);
const Color _bleu = Color(0xFF123B68);
const Color _fond = Color(0xFFF4F8FC);
const Color _bordure = Color(0xFFDCE5EF);
const Color _texteSecondaire = Color(0xFF64748B);

class ListePatientsPage extends StatefulWidget {
  final UtilisateurService service;

  const ListePatientsPage({super.key, required this.service});

  @override
  State<ListePatientsPage> createState() => _ListePatientsPageState();
}

class _ListePatientsPageState extends State<ListePatientsPage> {
  final TextEditingController rechercheController = TextEditingController();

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
        builder: (_) => Scaffold(
          appBar: AppBar(
            backgroundColor: _bleuFonce,
            foregroundColor: Colors.white,
            title: const Text('Consultation'),
          ),
          body: ConsultationsPage(service: widget.service),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get patientsFiltres {
    final recherche = rechercheController.text.toLowerCase().trim();

    if (recherche.isEmpty) return patients;

    return patients.where((patient) {
      final nomComplet =
          '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}'.toLowerCase();
      final numero = patient['numero']?.toString().toLowerCase() ?? '';

      return nomComplet.contains(recherche) || numero.contains(recherche);
    }).toList();
  }

  @override
  void dispose() {
    rechercheController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contour = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: _bordure),
    );

    return Scaffold(
      backgroundColor: _fond,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Patients - Dossiers médicaux',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      color: _bleuFonce,
                    ),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _bleuFonce,
                    ),
                    onPressed: _ouvrirConsultations,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nouvelle consultation'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: rechercheController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Nom ou numéro de dossier...',
                  prefixIcon: const Icon(Icons.search, color: _bleu),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(rechercheController.clear),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: contour,
                  enabledBorder: contour,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                chargement || erreur != null
                    ? 'Liste des patients'
                    : 'Liste des patients (${patientsFiltres.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _bleuFonce,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(child: construireListe()),
            ],
          ),
        ),
      ),
    );
  }

  Widget construireListe() {
    if (chargement) {
      return const Center(child: CircularProgressIndicator(color: _bleu));
    }

    if (erreur != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 50, color: Colors.red),
            const SizedBox(height: 12),
            const Text('Impossible de charger les patients.'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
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
        child: Text(
          'Aucun patient trouvé.',
          style: TextStyle(color: _texteSecondaire),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: chargerPatients,
      child: ListView.builder(
        itemCount: patientsFiltres.length,
        itemBuilder: (context, index) => CartePatient(
          patient: patientsFiltres[index],
          service: widget.service,
        ),
      ),
    );
  }
}

class CartePatient extends StatelessWidget {
  final Map<String, dynamic> patient;
  final UtilisateurService service;

  const CartePatient({
    super.key,
    required this.patient,
    required this.service,
  });

  String _derniereConsultation() {
    final date = DateTime.tryParse(
      patient['date_derniere_consultation']?.toString() ?? '',
    )?.toLocal();

    if (date == null) return 'Aucune consultation enregistrée';

    final jour = date.day.toString().padLeft(2, '0');
    final mois = date.month.toString().padLeft(2, '0');

    return 'Dernière consultation : $jour/$mois/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final details = [
      patient['numero']?.toString() ?? '',
      patient['sexe']?.toString() ?? '',
      if (patient['age'] != null) '${patient['age']} ans',
      patient['telephone']?.toString() ?? '',
    ].where((texte) => texte.isNotEmpty).join('  ·  ');

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: _bordure),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE5F1FC),
          child: Icon(Icons.person_outline, color: _bleu),
        ),
        title: Text(
          '${patient['nom'] ?? ''} ${patient['prenom'] ?? ''}'.trim(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: _bleuFonce,
          ),
        ),
        subtitle: Text('$details\n${_derniereConsultation()}'),
        trailing: const Icon(Icons.chevron_right, color: _bleu),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => DetailDossierPage(
                patient: patient,
                service: service,
              ),
            ),
          );
        },
      ),
    );
  }
}
