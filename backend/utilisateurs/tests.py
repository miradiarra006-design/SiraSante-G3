import base64
import json

from django.contrib.auth.models import Group, User
from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from patients.models import Patient

from .roles import (
    MODULE_CAISSE,
    MODULE_PATIENTS,
    MODULE_UTILISATEURS,
    ROLE_ADMIN,
    ROLE_AGENT_ACCUEIL,
    ROLE_CAISSIER,
    ROLE_MEDECIN,
    ROLE_PHARMACIEN,
    ROLE_SAGE_FEMME,
    TABLEAU_ACCUEIL,
    TABLEAU_ADMINISTRATION,
    TABLEAU_CAISSE,
    TABLEAU_MEDICAL,
    TABLEAU_PHARMACIE,
    creer_roles,
)

MOT_DE_PASSE = "MotDePasseTest2026!"


def creer_compte(username, role=None, **extra):
    utilisateur = User.objects.create_user(
        username=username,
        password=MOT_DE_PASSE,
        **extra
    )

    if role:
        groupe, _ = Group.objects.get_or_create(name=role)
        utilisateur.groups.add(groupe)

    return utilisateur


def client_pour(username, mot_de_passe=MOT_DE_PASSE):
    identifiants = base64.b64encode(
        f"{username}:{mot_de_passe}".encode()
    ).decode()

    client = APIClient()
    client.credentials(
        HTTP_AUTHORIZATION=f"Basic {identifiants}"
    )

    return client


@override_settings(
    PASSWORD_HASHERS=[
        "django.contrib.auth.hashers.MD5PasswordHasher",
    ]
)
class BaseRoleTest(TestCase):
    """Jeu de comptes couvrant les principaux rôles."""

    @classmethod
    def setUpTestData(cls):
        creer_roles()

        cls.admin = creer_compte(
            "admin_test", is_superuser=True, is_staff=True
        )
        cls.agent = creer_compte("agent_test", ROLE_AGENT_ACCUEIL)
        cls.caissier = creer_compte("caissier_test", ROLE_CAISSIER)
        cls.medecin = creer_compte("medecin_test", ROLE_MEDECIN)
        cls.sage_femme = creer_compte("sf_test", ROLE_SAGE_FEMME)
        cls.pharmacien = creer_compte("pharma_test", ROLE_PHARMACIEN)


class ProfilViewTests(BaseRoleTest):
    """GET /api/moi/ doit renvoyer le bon tableau de bord et les bons modules."""

    def profil(self, username):
        reponse = client_pour(username).get("/api/moi/")

        self.assertEqual(
            reponse.status_code, 200,
            msg=f"{username} -> {reponse.status_code} {reponse.content}"
        )

        return json.loads(reponse.content)

    def test_administrateur_obtient_tableau_administration(self):
        profil = self.profil("admin_test")

        self.assertEqual(profil["role"], ROLE_ADMIN)
        self.assertEqual(profil["tableau"], TABLEAU_ADMINISTRATION)
        self.assertIn(MODULE_UTILISATEURS, profil["modules"])

    def test_agent_accueil_obtient_tableau_accueil(self):
        profil = self.profil("agent_test")

        self.assertEqual(profil["role"], ROLE_AGENT_ACCUEIL)
        self.assertEqual(profil["tableau"], TABLEAU_ACCUEIL)
        self.assertEqual(
            profil["modules"], ["accueil", "patients"]
        )

    def test_caissier_obtient_tableau_caisse(self):
        profil = self.profil("caissier_test")

        self.assertEqual(profil["role"], ROLE_CAISSIER)
        self.assertEqual(profil["tableau"], TABLEAU_CAISSE)
        self.assertIn(MODULE_CAISSE, profil["modules"])
        self.assertNotIn(MODULE_UTILISATEURS, profil["modules"])

    def test_medecin_obtient_tableau_medical(self):
        profil = self.profil("medecin_test")

        self.assertEqual(profil["role"], ROLE_MEDECIN)
        self.assertEqual(profil["tableau"], TABLEAU_MEDICAL)
        self.assertIn("medical", profil["modules"])
        self.assertIn("consultations", profil["modules"])
        self.assertNotIn(MODULE_CAISSE, profil["modules"])

    def test_sage_femme_obtient_tableau_medical_et_cpn(self):
        profil = self.profil("sf_test")

        self.assertEqual(profil["tableau"], TABLEAU_MEDICAL)
        self.assertIn("cpn", profil["modules"])
        self.assertNotIn(MODULE_CAISSE, profil["modules"])

    def test_pharmacien_obtient_tableau_pharmacie(self):
        profil = self.profil("pharma_test")

        self.assertEqual(profil["tableau"], TABLEAU_PHARMACIE)
        self.assertIn("pharmacie", profil["modules"])
        self.assertNotIn("medical", profil["modules"])
        self.assertNotIn(MODULE_CAISSE, profil["modules"])

    def test_titre_du_tableau_est_personnalise(self):
        profil = self.profil("agent_test")

        self.assertEqual(
            profil["tableau_titre"], "Tableau de bord Accueil"
        )

    def test_compte_sans_role_refuse(self):
        creer_compte("sans_role")

        reponse = client_pour("sans_role").get("/api/moi/")

        self.assertEqual(reponse.status_code, 403)
        self.assertEqual(
            json.loads(reponse.content)["code"], "sans_role"
        )

    def test_utilisateur_non_authentifie_refuse(self):
        reponse = APIClient().get("/api/moi/")

        # DRF renvoie 403 quand l'authentificateur prioritaire est
        # SessionAuthentication ; l'essentiel est que l'accès soit refusé.
        self.assertIn(reponse.status_code, (401, 403))

    def test_mauvais_mot_de_passe_refuse(self):
        reponse = client_pour(
            "agent_test", "MauvaisMotDePasse!"
        ).get("/api/moi/")

        self.assertIn(reponse.status_code, (401, 403))


class CloisonnementUtilisateursTests(BaseRoleTest):
    """La gestion des comptes reste réservée à l'administrateur."""

    def test_administrateur_liste_les_comptes(self):
        reponse = client_pour("admin_test").get("/api/utilisateurs/")

        self.assertEqual(reponse.status_code, 200)

    def test_agent_accueil_ne_peut_pas_lister_les_comptes(self):
        reponse = client_pour("agent_test").get("/api/utilisateurs/")

        self.assertEqual(reponse.status_code, 403)

    def test_caissier_ne_peut_pas_lister_les_comptes(self):
        reponse = client_pour("caissier_test").get("/api/utilisateurs/")

        self.assertEqual(reponse.status_code, 403)

    def test_medecin_ne_peut_pas_creer_de_compte(self):
        reponse = client_pour("medecin_test").post(
            "/api/utilisateurs/",
            {
                "username": "pirate",
                "password": "MotDePasseTest2026!",
                "first_name": "X",
                "last_name": "Y",
                "role": ROLE_ADMIN,
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 403)
        self.assertFalse(
            User.objects.filter(username="pirate").exists()
        )


class CloisonnementPatientsTests(BaseRoleTest):

    @classmethod
    def setUpTestData(cls):
        super().setUpTestData()

        cls.patient = Patient.objects.create(
            nom="Diallo",
            prenom="Awa",
            age=30,
            sexe="F",
            telephone="76000000",
            quartier="Benkadi",
        )

    def donnees_patient(self, telephone="76000001"):
        return {
            "nom": "Traoré",
            "prenom": "Moussa",
            "age": 41,
            "sexe": "M",
            "telephone": telephone,
            "quartier": "Benkadi",
        }

    def test_agent_accueil_peut_enregistrer_un_patient(self):
        reponse = client_pour("agent_test").post(
            "/api/patients/enregistrer/",
            self.donnees_patient(),
            format="json",
        )

        self.assertEqual(
            reponse.status_code, 201, msg=reponse.content
        )
        self.assertTrue(
            Patient.objects.filter(telephone="76000001").exists()
        )

    def test_caissier_ne_peut_pas_enregistrer_un_patient(self):
        reponse = client_pour("caissier_test").post(
            "/api/patients/enregistrer/",
            self.donnees_patient("76000002"),
            format="json",
        )

        self.assertEqual(reponse.status_code, 403)
        self.assertFalse(
            Patient.objects.filter(telephone="76000002").exists()
        )

    def test_medecin_ne_peut_pas_enregistrer_un_patient(self):
        reponse = client_pour("medecin_test").post(
            "/api/patients/enregistrer/",
            self.donnees_patient("76000003"),
            format="json",
        )

        self.assertEqual(reponse.status_code, 403)

    def test_tous_les_roles_peuvent_rechercher_un_patient(self):
        for username in [
            "admin_test", "agent_test", "caissier_test",
            "medecin_test", "sf_test", "pharma_test",
        ]:
            reponse = client_pour(username).get(
                "/api/patients/recherche/?telephone=76000000"
            )

            self.assertEqual(
                reponse.status_code, 200,
                msg=f"{username} -> {reponse.status_code}"
            )
            self.assertEqual(len(json.loads(reponse.content)), 1)

    def test_agent_accueil_ne_peut_pas_lire_un_dossier_medical(self):
        reponse = client_pour("agent_test").get(
            f"/api/patients/{self.patient.id}/dossier/"
        )

        self.assertEqual(reponse.status_code, 403)

    def test_caissier_ne_peut_pas_lire_un_dossier_medical(self):
        reponse = client_pour("caissier_test").get(
            f"/api/patients/{self.patient.id}/dossier/"
        )

        self.assertEqual(reponse.status_code, 403)

    def test_medecin_peut_lire_un_dossier_medical(self):
        reponse = client_pour("medecin_test").get(
            f"/api/patients/{self.patient.id}/dossier/"
        )

        self.assertEqual(
            reponse.status_code, 200, msg=reponse.content
        )

    def test_recherche_sans_telephone_ne_fuite_rien(self):
        reponse = client_pour("agent_test").get(
            "/api/patients/recherche/"
        )

        self.assertEqual(reponse.status_code, 200)
        self.assertEqual(json.loads(reponse.content), [])
