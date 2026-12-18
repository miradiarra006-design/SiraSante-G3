from types import SimpleNamespace
from unittest.mock import MagicMock

from django.contrib.auth.models import Group, User
from django.test import SimpleTestCase
from rest_framework.test import APITestCase

from utilisateurs.permissions import PeutConsulterDossierMedical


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
# VALIDATION DE L'ENREGISTREMENT — US04 (RG02, RG03)
# ==========================================

class TestValidationEnregistrementPatient(APITestCase):
    """[FR] Vérifie l'obligation date de naissance/âge et le refus des doublons."""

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
            "/api/patients/enregistrer/", donnees, format="json"
        )
        self.assertEqual(reponse.status_code, 400)

    def test_age_suffit_sans_date_de_naissance(self):
        donnees = {**self.donnees, "age": 45}
        del donnees["date_naissance"]
        reponse = self.client.post(
            "/api/patients/enregistrer/", donnees, format="json"
        )
        self.assertEqual(reponse.status_code, 201)

    def test_doublon_refuse(self):
        premiere = self.client.post(
            "/api/patients/enregistrer/", self.donnees, format="json"
        )
        self.assertEqual(premiere.status_code, 201)
        seconde = self.client.post(
            "/api/patients/enregistrer/", self.donnees, format="json"
        )
        self.assertEqual(seconde.status_code, 400)
