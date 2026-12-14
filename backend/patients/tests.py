from types import SimpleNamespace
from unittest.mock import MagicMock

from django.test import SimpleTestCase

from utilisateurs.permissions import (
    PeutConsulterDossierMedical,
    PeutEnregistrerPatient,
    PeutRechercherPatient,
)


ROLES_AUTORISES = {
    PeutConsulterDossierMedical: {
        "Médecin",
        "Sage-femme",
    },
    PeutEnregistrerPatient: {
        "Administrateur",
        "Agent d'accueil",
    },
    PeutRechercherPatient: {
        "Administrateur",
        "Agent d'accueil",
        "Caissier",
        "Médecin",
        "Sage-femme",
        "Pharmacien",
        "Infirmier",
        "Responsable",
        "Agent suivi CPN",
    },
}


class BasePermissionTest(SimpleTestCase):

    def autoriser(self, permission, role=None, authentifie=True):
        utilisateur = SimpleNamespace(
            is_authenticated=authentifie
        )

        utilisateur.groups = MagicMock()
        utilisateur.groups.filter.return_value.exists.return_value = (
            role in ROLES_AUTORISES[type(permission)]
        )

        request = SimpleNamespace(user=utilisateur)

        return permission.has_permission(request, None)


class TestPermissionDossierMedical(BasePermissionTest):
    """
    Tests des autorisations de consultation des dossiers médicaux.
    """

    def setUp(self):
        self.permission = PeutConsulterDossierMedical()

    def test_medecin_peut_consulter(self):
        self.assertTrue(
            self.autoriser(self.permission, "Médecin")
        )

    def test_sage_femme_peut_consulter(self):
        self.assertTrue(
            self.autoriser(self.permission, "Sage-femme")
        )

    def test_agent_accueil_ne_peut_pas_consulter(self):
        self.assertFalse(
            self.autoriser(self.permission, "Agent d'accueil")
        )

    def test_caissier_ne_peut_pas_consulter(self):
        self.assertFalse(
            self.autoriser(self.permission, "Caissier")
        )

    def test_utilisateur_non_connecte_ne_peut_pas_consulter(self):
        self.assertFalse(
            self.autoriser(self.permission, authentifie=False)
        )


class TestPermissionEnregistrerPatient(BasePermissionTest):

    def setUp(self):
        self.permission = PeutEnregistrerPatient()

    def test_agent_accueil_peut_enregistrer(self):
        self.assertTrue(
            self.autoriser(self.permission, "Agent d'accueil")
        )

    def test_administrateur_peut_enregistrer(self):
        self.assertTrue(
            self.autoriser(self.permission, "Administrateur")
        )

    def test_caissier_ne_peut_pas_enregistrer(self):
        self.assertFalse(
            self.autoriser(self.permission, "Caissier")
        )

    def test_medecin_ne_peut_pas_enregistrer(self):
        self.assertFalse(
            self.autoriser(self.permission, "Médecin")
        )

    def test_role_inconnu_ne_peut_pas_enregistrer(self):
        self.assertFalse(
            self.autoriser(self.permission, "Inconnu")
        )


class TestPermissionRechercherPatient(BasePermissionTest):

    def setUp(self):
        self.permission = PeutRechercherPatient()

    def test_caissier_peut_rechercher(self):
        self.assertTrue(
            self.autoriser(self.permission, "Caissier")
        )

    def test_medecin_peut_rechercher(self):
        self.assertTrue(
            self.autoriser(self.permission, "Médecin")
        )

    def test_role_inconnu_ne_peut_pas_rechercher(self):
        self.assertFalse(
            self.autoriser(self.permission, "Inconnu")
        )
