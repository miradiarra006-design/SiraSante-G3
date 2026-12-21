import json
from datetime import timedelta
from types import SimpleNamespace
from unittest.mock import MagicMock

from django.contrib.auth.models import Group, User
from django.test import SimpleTestCase, TestCase
from django.utils import timezone
from rest_framework.test import APITestCase, APIClient

from .models import Consultation, Patient, Visite
from utilisateurs.permissions import PeutConsulterDossierMedical
from utilisateurs.roles import ROLE_MEDECIN


class TestPermissionDossierMedical(SimpleTestCase):
    """
    Tests des autorisations de consultation des dossiers médicaux.
    """

    def setUp(self):
        self.permission = PeutConsulterDossierMedical()

    def creer_utilisateur(self, authentifie, role=None):
        utilisateur = SimpleNamespace(
            is_authenticated=authentifie
        )

        utilisateur.groups = MagicMock()
        utilisateur.groups.filter.return_value.exists.return_value = (
            role in ["Médecin", "Sage-femme"]
        )

        return utilisateur

    def creer_request(self, utilisateur):
        return SimpleNamespace(user=utilisateur)

    def test_medecin_peut_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Médecin")
        request = self.creer_request(utilisateur)

        resultat = self.permission.has_permission(request, None)

        self.assertTrue(resultat)

    def test_sage_femme_peut_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Sage-femme")
        request = self.creer_request(utilisateur)

        resultat = self.permission.has_permission(request, None)

        self.assertTrue(resultat)

    def test_agent_accueil_ne_peut_pas_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Agent d'accueil")
        request = self.creer_request(utilisateur)

        resultat = self.permission.has_permission(request, None)

        self.assertFalse(resultat)

    def test_caissier_ne_peut_pas_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Caissier")
        request = self.creer_request(utilisateur)

        resultat = self.permission.has_permission(request, None)

        self.assertFalse(resultat)

    def test_utilisateur_non_connecte_ne_peut_pas_consulter(self):
        utilisateur = self.creer_utilisateur(False)
        request = self.creer_request(utilisateur)

        resultat = self.permission.has_permission(request, None)

        self.assertFalse(resultat)


# ==========================================
# VALIDATION DE L'ENREGISTREMENT — US04
# ==========================================

class TestValidationEnregistrementPatient(APITestCase):
    """Vérifie l'obligation date de naissance/âge et le refus des doublons."""

    def setUp(self):
        Group.objects.get_or_create(name="Agent d'accueil")
        self.accueil = User.objects.create_user("accueil", password="x")
        self.accueil.groups.add(Group.objects.get(name="Agent d'accueil"))
        self.client.force_authenticate(self.accueil)

        self.donnees = {
            "nom": "Diarra",
            "prenom": "Fatoumata",
            "date_naissance": "1994-03-12",
            "sexe": "F",
            "telephone": "76123456",
            "quartier": "Missabougou",
        }

    def test_date_naissance_ou_age_obligatoire(self):
        donnees = {**self.donnees}
        del donnees["date_naissance"]

        reponse = self.client.post(
            "/api/patients/enregistrer/",
            donnees,
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)

    def test_age_suffit_sans_date_de_naissance(self):
        donnees = {**self.donnees, "age": 45}
        del donnees["date_naissance"]

        reponse = self.client.post(
            "/api/patients/enregistrer/",
            donnees,
            format="json",
        )

        self.assertEqual(reponse.status_code, 201)

    def test_doublon_refuse(self):
        premiere = self.client.post(
            "/api/patients/enregistrer/",
            self.donnees,
            format="json",
        )
        self.assertEqual(premiere.status_code, 201)

        seconde = self.client.post(
            "/api/patients/enregistrer/",
            self.donnees,
            format="json",
        )
        self.assertEqual(seconde.status_code, 400)


# ==========================================
# DATE DE DERNIÈRE CONSULTATION
# ==========================================

class DateDerniereConsultationTests(TestCase):

    def test_liste_patients_renvoie_la_derniere_date_de_consultation(self):
        medecin = User.objects.create_user(
            username="medecin_dates",
            password="test",
        )

        groupe, _ = Group.objects.get_or_create(name=ROLE_MEDECIN)
        medecin.groups.add(groupe)

        patient_avec_consultation = Patient.objects.create(
            nom="Traore",
            prenom="Aminata",
            sexe="F",
            telephone="76000001",
            quartier="Centre",
        )

        patient_sans_consultation = Patient.objects.create(
            nom="Diallo",
            prenom="Moussa",
            sexe="M",
            telephone="76000002",
            quartier="Nord",
        )

        date_consultation = timezone.now() - timedelta(days=2)

        visite = Visite.objects.create(
            patient=patient_avec_consultation,
            utilisateur=medecin,
            date_reelle=date_consultation,
            service="Consultation générale",
            statut="terminee",
        )

        Consultation.objects.create(
            visite=visite,
            utilisateur=medecin,
            motif="Suivi",
            statut="terminee",
        )

        client = APIClient()
        client.force_authenticate(user=medecin)

        response = client.get("/api/patients/")

        self.assertEqual(response.status_code, 200)

        response.render()

        patients = {
            patient["id"]: patient
            for patient in json.loads(response.content)
        }

        self.assertEqual(
            patients[patient_avec_consultation.id][
                "date_derniere_consultation"
            ][:10],
            date_consultation.date().isoformat(),
        )

        self.assertIsNone(
            patients[patient_sans_consultation.id][
                "date_derniere_consultation"
            ]
        )