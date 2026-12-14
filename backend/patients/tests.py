from types import SimpleNamespace
from unittest.mock import MagicMock

from django.test import SimpleTestCase, TestCase
from utilisateurs.permissions import PeutConsulterDossierMedical
from rest_framework.test import APIRequestFactory, force_authenticate
from rest_framework import status

from patients.views import ConsulterDossierMedicalView


class TestPermissionDossierMedical(SimpleTestCase):
    """Tests des autorisations de consultation des dossiers médicaux."""

    def setUp(self):
        self.permission = PeutConsulterDossierMedical()

    def creer_utilisateur(self, authentifie, role=None):
        utilisateur = SimpleNamespace(is_authenticated=authentifie)
        utilisateur.groups = MagicMock()

        utilisateur.groups.filter.return_value.exists.return_value = (
            role in ["Médecin", "Sage-femme"]
        )

        return utilisateur

    def creer_request(self, utilisateur):
        return SimpleNamespace(user=utilisateur)

    def test_medecin_peut_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Médecin")
        self.assertTrue(
            self.permission.has_permission(
                self.creer_request(utilisateur), None
            )
        )

    def test_sage_femme_peut_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Sage-femme")
        self.assertTrue(
            self.permission.has_permission(
                self.creer_request(utilisateur), None
            )
        )

    def test_agent_accueil_ne_peut_pas_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Agent d'accueil")
        self.assertFalse(
            self.permission.has_permission(
                self.creer_request(utilisateur), None
            )
        )

    def test_caissier_ne_peut_pas_consulter(self):
        utilisateur = self.creer_utilisateur(True, "Caissier")
        self.assertFalse(
            self.permission.has_permission(
                self.creer_request(utilisateur), None
            )
        )

    def test_utilisateur_non_connecte_ne_peut_pas_consulter(self):
        utilisateur = self.creer_utilisateur(False)
        self.assertFalse(
            self.permission.has_permission(
                self.creer_request(utilisateur), None
            )
        )


class TestAutorisationDossierMedical(TestCase):
    """Vérifie les autorisations HTTP de l'API US02."""

    def setUp(self):
        self.factory = APIRequestFactory()
        self.vue = ConsulterDossierMedicalView.as_view()
        self.url = "/api/patients/1/dossier/"

    def creer_utilisateur(self, role):
        utilisateur = SimpleNamespace(is_authenticated=True)
        utilisateur.groups = MagicMock()

        utilisateur.groups.filter.return_value.exists.return_value = (
            role in ["Médecin", "Sage-femme"]
        )

        return utilisateur

    def test_agent_accueil_recoit_403(self):
        self.verifier_refus("Agent d'accueil")

    def test_caissier_recoit_403(self):
        self.verifier_refus("Caissier")

    def test_medecin_est_autorise(self):
        self.verifier_autorisation("Médecin")

    def test_sage_femme_est_autorisee(self):
        self.verifier_autorisation("Sage-femme")

    def verifier_refus(self, role):
        utilisateur = self.creer_utilisateur(role)
        request = self.factory.get(self.url)
        force_authenticate(request, user=utilisateur)

        response = self.vue(request, pk=1)

        self.assertEqual(
            response.status_code,
            status.HTTP_403_FORBIDDEN
        )

    def verifier_autorisation(self, role):
        utilisateur = self.creer_utilisateur(role)
        request = self.factory.get(self.url)
        force_authenticate(request, user=utilisateur)

        response = self.vue(request, pk=1)

        # La permission est acceptée. La réponse peut être 404
        # si le patient de test n'existe pas encore.
        self.assertNotEqual(
            response.status_code,
            status.HTTP_403_FORBIDDEN
        )