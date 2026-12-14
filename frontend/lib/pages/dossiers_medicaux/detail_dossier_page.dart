import 'package:flutter/material.dart';

class DetailDossierPage extends StatelessWidget {
  final Map<String, dynamic> patient;

  const DetailDossierPage({
    super.key,
    required this.patient,
  });

  static const Color vert = Color(0xFF087F5B);
  static const Color fond = Color(0xFFF5F7F6);

  @override
  Widget build(BuildContext context) {
    final String nomComplet =
        '${patient['prenom'] ?? ''} ${patient['nom'] ?? ''}'.trim();

    return Scaffold(
      backgroundColor: fond,
      appBar: AppBar(
        backgroundColor: vert,
        foregroundColor: Colors.white,
        title: const Text(
          'Dossier médical',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // INFORMATIONS DU PATIENT
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 30,
                        backgroundColor: Color(0xFFE2F3EC),
                        child: Icon(
                          Icons.person,
                          size: 35,
                          color: vert,
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nomComplet.isEmpty
                                  ? 'Patient'
                                  : nomComplet,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'N° ${patient['numero'] ?? 'Non renseigné'}',
                              style: const TextStyle(
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 30),
                  _information(
                    'Sexe',
                    patient['sexe']?.toString() ?? 'Non renseigné',
                  ),
                  _information(
                    'Âge',
                    '${patient['age'] ?? 'Non renseigné'} ans',
                  ),
                  _information(
                    'Téléphone',
                    patient['telephone']?.toString() ?? 'Non renseigné',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            // HISTORIQUE MEDICAL
            const Text(
              'Historique médical',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: vert,
              ),
            ),

            const SizedBox(height: 15),

            _carteConsultation(
              date: '10 décembre 2026',
              medecin: 'Dr Amadou Traoré',
              motif: 'Fièvre et maux de tête',
              diagnostic: 'Paludisme simple (exemple fictif)',
              prescription: 'Traitement antipaludique',
            ),

            const SizedBox(height: 15),

            _carteConsultation(
              date: '15 novembre 2026',
              medecin: 'Dr Fatoumata Coulibaly',
              motif: 'Douleurs abdominales',
              diagnostic: 'Troubles digestifs (exemple fictif)',
              prescription: 'Traitement symptomatique',
            ),

            const SizedBox(height: 25),

            // MESSAGE
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFFE2F3EC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: vert),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ces informations sont des données fictives '
                      'de démonstration. Elles seront remplacées '
                      'par les données provenant du backend.',
                      style: TextStyle(fontSize: 12),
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

  Widget _information(String titre, String valeur) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              titre,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              valeur,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _carteConsultation({
    required String date,
    required String medecin,
    required String motif,
    required String diagnostic,
    required String prescription,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EAE7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_month,
                color: vert,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  date,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const Divider(height: 25),

          _detail('Médecin', medecin),
          _detail('Motif', motif),
          _detail('Diagnostic', diagnostic),
          _detail('Prescription', prescription),
        ],
      ),
    );
  }

  Widget _detail(String titre, String valeur) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titre,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            valeur,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}