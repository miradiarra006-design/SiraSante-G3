import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/pages/enregistrement_patient_page.dart';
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

  testWidgets("le menu de l'agent d'accueil ne contient plus Consultations", (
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
          username: 'accueil',
          role: "Agent d'accueil",
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Consultations'), findsNothing);
    expect(find.text('Patients'), findsOneWidget);
    expect(find.text('Rapports'), findsOneWidget);
  });

  testWidgets("l'écran d'enregistrement patient ne montre pas Consultations", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: EnregistrerPatientPage(
          service: _UtilisateurServiceFactice(),
          username: 'accueil',
          role: "Agent d'accueil",
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Consultations'), findsNothing);
    expect(find.text('Patients'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: EnregistrerPatientPage(
          service: _UtilisateurServiceFactice(),
          username: 'caisse',
          role: 'Caissier',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Consultations'), findsNothing);
    expect(find.text('Caisse'), findsOneWidget);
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
    'le tableau de bord admin donne accès à la gestion des comptes',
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

      expect(find.text('Créer un ticket'), findsNothing);
      expect(find.text('Caisse'), findsNothing);
      expect(find.text('Consultations'), findsNothing);
      expect(find.text('Utilisateurs'), findsOneWidget);
      expect(find.text('Gestion des utilisateurs'), findsOneWidget);

      await tester.tap(find.text('Utilisateurs').first);
      await tester.pumpAndSettle();

      expect(find.text('Ajouter un utilisateur'), findsOneWidget);
    },
  );
}
