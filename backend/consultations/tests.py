from datetime import timedelta

from django.utils import timezone
from rest_framework.test import APITestCase

from caisse.models import Tarif, Ticket
from caisse.tests import creer_patient, creer_utilisateur


class ConsultationTests(APITestCase):
    """US06 : date réelle de la consultation, indépendante de la date prévue (RG03, RG10)."""

    def setUp(self):
        self.medecin = creer_utilisateur("Médecin")
        self.client.force_authenticate(self.medecin)
        self.patient = creer_patient()
        self.ticket = self.nouveau_ticket()

    def nouveau_ticket(self, patient=None, statut="PAYE"):
        return Ticket.objects.create(patient=patient or self.patient, montant_applique=1000, statut=statut,
                                     tarif=Tarif.objects.get(categorie="CONSULTATION_ADULTE"))

    def corps(self, **extra):
        return {"patient": self.patient.pk, "ticket_numero": self.ticket.numero, "motif": "Fièvre", **extra}

    def creer(self, **extra):
        return self.client.post("/api/consultations/", self.corps(**extra), format="json")

    def test_date_reelle_distincte_de_la_date_prevue(self):
        prevue = timezone.localdate() - timedelta(days=3)
        r = self.creer(date_prevue=str(prevue))
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["ecart_jours"], 3)  # patient en retard, reçu quand même

    def test_date_reelle_saisie_est_conservee(self):
        hier = timezone.now() - timedelta(days=1)
        r = self.creer(date_reelle=hier.isoformat())
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.json()["date_reelle"][:10], hier.date().isoformat())

    def test_date_reelle_par_defaut_maintenant(self):
        r = self.creer()
        self.assertEqual(r.json()["date_reelle"][:10], timezone.now().date().isoformat())

    def test_date_reelle_dans_le_futur_refusee(self):
        futur = (timezone.now() + timedelta(days=2)).isoformat()
        self.assertEqual(self.creer(date_reelle=futur).status_code, 400)

    def test_pas_de_consultation_sans_ticket_rg03(self):
        corps = {"patient": self.patient.pk, "motif": "x"}
        self.assertEqual(self.client.post("/api/consultations/", corps, format="json").status_code, 400)

    def test_ticket_non_paye_refuse(self):
        self.ticket.statut = "EN_ATTENTE"
        self.ticket.save()
        self.assertEqual(self.creer().status_code, 400)

    def test_ticket_d_un_autre_patient_refuse(self):
        autre = creer_patient("Keita", None, "70000001", age=30)
        r = self.client.post("/api/consultations/", self.corps(patient=autre.pk), format="json")
        self.assertEqual(r.status_code, 400)

    def test_ticket_utilisable_une_seule_fois(self):
        self.assertEqual(self.creer().status_code, 201)
        self.assertEqual(self.creer().status_code, 400)

    def test_urgence_a_paiement_differe_acceptee(self):
        self.ticket.statut, self.ticket.urgence = "DIFFERE", True
        self.ticket.save()
        self.assertEqual(self.creer().status_code, 201)

    def test_apparait_dans_le_dossier_medical(self):
        self.creer()
        r = self.client.get(f"/api/patients/{self.patient.pk}/dossier/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["visites"][0]["consultation"]["motif"], "Fièvre")

    def test_validation_puis_consultation_verrouillee_rg10(self):
        id_ = self.creer().data["id"]
        self.assertEqual(self.client.post(f"/api/consultations/{id_}/valider/").data["statut"], "VALIDEE")
        r = self.client.patch(f"/api/consultations/{id_}/", {"motif": "autre"}, format="json")
        self.assertEqual(r.status_code, 409)

    def test_modification_avant_validation(self):
        id_ = self.creer().data["id"]
        r = self.client.patch(f"/api/consultations/{id_}/", {"diagnostic": "Paludisme"}, format="json")
        self.assertEqual((r.status_code, r.data["diagnostic"]), (200, "Paludisme"))

    def test_liste_filtree_par_patient(self):
        self.creer()
        self.assertEqual(len(self.client.get(f"/api/consultations/?patient={self.patient.pk}").data), 1)
        self.assertEqual(len(self.client.get("/api/consultations/?patient=99999").data), 0)

    def test_roles(self):
        for role, attendu in [("Infirmier", 201), ("Sage-femme", 201), ("Caissier", 403), ("Agent d'accueil", 403)]:
            self.client.force_authenticate(creer_utilisateur(role))
            self.ticket = self.nouveau_ticket()
            self.assertEqual(self.creer().status_code, attendu, role)
