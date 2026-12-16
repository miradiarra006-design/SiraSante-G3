from types import SimpleNamespace
from unittest.mock import MagicMock

from django.test import SimpleTestCase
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