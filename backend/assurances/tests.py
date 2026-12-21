from datetime import date, timedelta

from rest_framework.test import APITestCase

from caisse.tests import creer_patient, creer_utilisateur


class AssuranceTests(APITestCase):
    """US05 : vérification de l'assurance d'un patient à l'accueil."""

    def setUp(self):
        self.client.force_authenticate(creer_utilisateur("Agent d'accueil"))
        self.patient = creer_patient()
        self.url = f"/api/patients/{self.patient.pk}/assurances/"

    def poster(self, **champs):
        return self.client.post(self.url, champs, format="json")

    def test_assurance_valide(self):
        r = self.poster(organisme="AMO", numero_assure="123")
        self.assertEqual((r.status_code, r.data["statut"]), (201, "VALIDE"))

    def test_informations_incompletes(self):
        self.assertEqual(self.poster(organisme="AMO").data["statut"], "INCOMPLETE")

    def test_assurance_expiree(self):
        hier = str(date.today() - timedelta(days=1))
        self.assertEqual(self.poster(organisme="AMO", numero_assure="9", date_validite=hier).data["statut"], "EXPIREE")

    def test_statut_du_patient(self):
        url = f"/api/patients/{self.patient.pk}/assurance-statut/"
        self.assertEqual(self.client.get(url).data["statut"], "AUCUNE")
        self.poster(organisme="AMO", numero_assure="123")
        self.assertEqual(self.client.get(url).data["statut"], "VALIDE")

    def test_reverification(self):
        id_ = self.poster(organisme="AMO", numero_assure="123").data["id"]
        r = self.client.post(f"/api/assurances/{id_}/verifier/")
        self.assertEqual((r.status_code, r.data["statut"]), (200, "VALIDE"))

    def test_roles_autorises(self):
        for role, attendu in [("Caissier", 201), ("Médecin", 403), ("Pharmacien", 403)]:
            self.client.force_authenticate(creer_utilisateur(role))
            self.assertEqual(self.poster(organisme="AMO", numero_assure="1").status_code, attendu, role)

    def test_patient_inconnu(self):
        r = self.client.get("/api/patients/99999/assurance-statut/")
        self.assertEqual(r.status_code, 404)
