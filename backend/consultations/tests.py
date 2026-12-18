from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APITestCase

from .models import Consultation

User = get_user_model()


class ConsultationModelTests(TestCase):
    def test_creation_consultation_par_defaut(self):
        medecin = User.objects.create_user(
            username="dr_diallo",
            password="password123",
        )
        consultation = Consultation.objects.create(
            patient_id=10,
            medecin=medecin,
            motif="Fièvre et céphalées",
        )

        self.assertEqual(consultation.statut, Consultation.Statut.EN_COURS)
        self.assertEqual(consultation.medecin, medecin)


class ConsultationAPITests(APITestCase):
    def setUp(self):
        self.medecin = User.objects.create_user(
            username="dr_traore",
            password="password123",
        )
        self.autre_medecin = User.objects.create_user(
            username="dr_coulibaly",
            password="password123",
        )

    def test_acces_refuse_sans_authentification(self):
        response = self.client.get("/api/consultations/")
        self.assertIn(
            response.status_code,
            (status.HTTP_401_UNAUTHORIZED, status.HTTP_403_FORBIDDEN),
        )

    def test_creation_et_filtrage_par_medecin(self):
        self.client.force_authenticate(user=self.medecin)

        payload = {
            "patient_id": 42,
            "motif": "Contrôle tension",
            "observations": "RAS",
        }
        create_res = self.client.post("/api/consultations/", payload, format="json")
        self.assertEqual(create_res.status_code, status.HTTP_201_CREATED)
        self.assertEqual(create_res.data["statut"], Consultation.Statut.EN_COURS)

        # Un autre médecin non-staff ne doit pas voir la consultation
        self.client.force_authenticate(user=self.autre_medecin)
        list_res = self.client.get("/api/consultations/")
        self.assertEqual(list_res.status_code, status.HTTP_200_OK)
        self.assertEqual(len(list_res.data), 0)
