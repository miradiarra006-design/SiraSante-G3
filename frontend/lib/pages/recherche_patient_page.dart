import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/utilisateur_service.dart';
import 'enregistrement_patient_page.dart';

class RecherchePatientPage extends StatefulWidget {
  final UtilisateurService service;

  /// Vrai uniquement pour les rôles autorisés à créer un patient
  /// (agent d'accueil, administrateur). Le backend revérifie ce droit.
  final bool peutEnregistrer;

  const RecherchePatientPage({
    super.key,
    required this.service,
    this.peutEnregistrer = false,
  });

  @override
  State<RecherchePatientPage> createState() =>
      _RecherchePatientPageState();
}

class _RecherchePatientPageState extends State<RecherchePatientPage> {
  final TextEditingController _telephoneController =
      TextEditingController();

  static const Color bleu = Color(0xFF123B68);
  static const Color bleuClair = Color(0xFFE8F3FC);
  static const Color fond = Color(0xFFF4F8FC);

  String recherche = '';
  String ongletActif = 'Tous';

  // Les données seront remplacées par celles du backend Django.
  List<Map<String, String>> patients = [];

bool chargement = false;
bool rechercheEffectuee = false;
String? erreur;

  List<Map<String, String>> get resultats {
    if (recherche.isEmpty) {
      return patients;
    }

    return patients.where((patient) {
      return patient['telephone'] == recherche;
    }).toList();
  }

  @override
  void dispose() {
    _telephoneController.dispose();
    super.dispose();
  }
Future<void> rechercherPatient() async {
  final telephone = _telephoneController.text.trim();

  if (telephone.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Veuillez saisir un numéro de téléphone.'),
      ),
    );
    return;
  }

  if (!RegExp(r'^[0-9]{8}$').hasMatch(telephone)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Veuillez saisir un numéro valide de 8 chiffres.',
        ),
      ),
    );
    return;
  }

  setState(() {
    chargement = true;
    erreur = null;
    recherche = telephone;
    ongletActif = 'Résultats';
  });

  try {
    final resultatsAPI =
        await widget.service.rechercherPatients(telephone);

    if (!mounted) return;

    setState(() {
      patients = resultatsAPI;
      rechercheEffectuee = true;
      chargement = false;
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      erreur = e.toString();
      chargement = false;
      rechercheEffectuee = true;
    });
  }
}
  

  void afficherTous() {
    setState(() {
      recherche = '';
      ongletActif = 'Tous';
      _telephoneController.clear();
    });
  }

  void selectionnerPatient(Map<String, String> patient) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Patient sélectionné : '
          '${patient['prenom']} ${patient['nom']}',
        ),
      ),
    );
  }

  Future<void> nouveauPatient() async {
  final resultat = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (context) => EnregistrementPatientPage(
        service: widget.service,
      ),
    ),
  );

  if (!mounted) return;

  if (resultat == true) {
    final telephone = _telephoneController.text.trim();

    if (telephone.isNotEmpty) {
      await rechercherPatient();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Patient enregistré avec succès.',
          ),
        ),
      );
    }
  }
}

  @override
  Widget build(BuildContext context) {
    final liste = resultats;

    // Pas de Scaffold ni d'AppBar ici : cette page est affichée DANS le
    // tableau de bord (IndexedStack). Un Scaffold imbriqué ajoutait une
    // deuxième barre de titre sous celle du tableau de bord.
    return ColoredBox(
      color: fond,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rechercher un patient',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 25),

            // Barre de recherche
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _telephoneController,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    onSubmitted: (_) => rechercherPatient(),
                    decoration: InputDecoration(
                      hintText: 'Numéro de téléphone du patient',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: rechercherPatient,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: bleu,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: const Icon(Icons.search),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 25),

            // Onglets
            Row(
              children: [
                _construireOnglet(
                  'Tous',
                  ongletActif == 'Tous',
                  afficherTous,
                ),
                const SizedBox(width: 8),
                _construireOnglet(
                  'Résultats',
                  ongletActif == 'Résultats',
                  () {
                    setState(() {
                      ongletActif = 'Résultats';
                    });
                  },
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Tableau des patients
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                    const Color(0xFFF0F3F7),
                  ),
                  columns: const [
                    DataColumn(label: Text('Nom')),
                    DataColumn(label: Text('Prénom')),
                    DataColumn(label: Text('Téléphone')),
                    DataColumn(label: Text('N° dossier')),
                    DataColumn(label: Text('Action')),
                  ],
                  rows: liste.map((patient) {
                    return DataRow(
                      cells: [
                        DataCell(Text(patient['nom'] ?? '')),
                        DataCell(Text(patient['prenom'] ?? '')),
                        DataCell(Text(patient['telephone'] ?? '')),
                        DataCell(
                          Text(patient['numero_dossier'] ?? ''),
                        ),
                        DataCell(
                          OutlinedButton(
                            onPressed: () {
                              selectionnerPatient(patient);
                            },
                            child: const Text('Sélectionner'),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Message si aucun patient n'est trouvé
            if (liste.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: bleuClair,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFD1E3F3),
                  ),
                ),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.account_circle,
                          color: bleu,
                          size: 32,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Aucun résultat ?',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Aucun patient ne correspond à ce numéro.',
                                style: TextStyle(
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.peutEnregistrer) ...[
                      const Divider(height: 30),
                      ElevatedButton.icon(
                        onPressed: nouveauPatient,
                        icon: const Icon(Icons.add),
                        label: const Text('Nouveau patient'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: bleu,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 15,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            if (liste.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 15),
                child: Text(
                  '${liste.length} patient(s) trouvé(s).',
                  style: const TextStyle(
                    color: Colors.black54,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _construireOnglet(
    String titre,
    bool actif,
    VoidCallback action,
  ) {
    return SizedBox(
      width: 115,
      height: 38,
      child: ElevatedButton(
        onPressed: action,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: actif ? bleu : Colors.white,
          foregroundColor: actif ? Colors.white : Colors.black87,
          side: BorderSide(
            color: actif ? bleu : Colors.grey.shade300,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(7),
          ),
        ),
        child: Text(titre),
      ),
    );
  }
}