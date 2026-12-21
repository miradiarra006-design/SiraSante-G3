import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/pages/recherche_patient_page.dart';
import 'package:frontend/pages/tableau_bord_page.dart';
import 'package:frontend/services/utilisateur_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _UtilisateurServiceFactice extends UtilisateurService {
  @override
  Future<List<dynamic>> obtenirPatients() async => [
    {
      'id': 1,
      'nom': 'Diarra',
      'prenom': 'Fatoumata',
      'numero_dossier': 'P-0001',
      'telephone': '76123456',
      'date_derniere_consultation': '2026-12-10T09:00:00Z',
    },
  ];

  @override
  Future<List<dynamic>> obtenirUtilisateurs() async => [];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('le raccourci ticket ouvre le choix du patient puis le ticket', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TableauBordPage(
          service: _UtilisateurServiceFactice(),
          username: 'accueil',
          role: "Agent d'accueil",
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Créer un ticket'));
    await tester.tap(find.text('Créer un ticket'));
    await tester.pumpAndSettle();

    expect(find.text('Choisir un patient'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ticket-patient-1')));
    await tester.pumpAndSettle();

    expect(find.text('Créer le ticket'), findsOneWidget);
    expect(find.text('Fatoumata Diarra'), findsNWidgets(2));
  });

  testWidgets('le menu Consultations ouvre le formulaire de consultation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: TableauBordPage(
          service: _UtilisateurServiceFactice(),
          username: 'medecin',
          role: 'Médecin',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Consultations').first);
    await tester.pumpAndSettle();

    expect(find.text('Téléphone du patient (8 chiffres)'), findsOneWidget);
    expect(
      find.text('Le module des consultations sera disponible prochainement.'),
      findsNothing,
    );
  });

  testWidgets('la recherche patient affiche la dernière date de consultation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecherchePatientPage(
            service: _UtilisateurServiceFactice(),
            onNouveauPatient: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dernière consultation'), findsOneWidget);
    expect(find.text('10/12/2026'), findsOneWidget);
  });

  testWidgets(
    'le tableau de bord admin donne accès aux opérations et aux comptes',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: TableauBordPage(
            service: _UtilisateurServiceFactice(),
            username: 'sira_admin',
            role: 'Administrateur',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Créer un ticket'), findsOneWidget);
      expect(find.text('Caisse'), findsOneWidget);
      expect(find.text('Consultations'), findsOneWidget);
      expect(find.text('Utilisateurs'), findsOneWidget);

      await tester.tap(find.text('Utilisateurs'));
      await tester.pumpAndSettle();

      expect(find.text('Ajouter un utilisateur'), findsOneWidget);

      await tester.tap(find.text('Tableau de bord'));
      await tester.pumpAndSettle();

      expect(find.text('Créer un ticket'), findsOneWidget);
    },
  );
}
