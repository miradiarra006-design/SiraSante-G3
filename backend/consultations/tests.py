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


class SynchronisationHorsLigneTests(APITestCase):
    """US07 : consultations saisies sans réseau puis envoyées (uuid, RG12, RG10)."""

    def setUp(self):
        self.client.force_authenticate(creer_utilisateur("Infirmier"))
        self.patient = creer_patient()

    def ticket(self):
        return Ticket.objects.create(patient=self.patient, montant_applique=1000, statut="PAYE",
                                     tarif=Tarif.objects.get(categorie="CONSULTATION_ADULTE"))

    def element(self, uid=None, ticket=None, modifie_le=None, **extra):
        import uuid
        return {"uuid": uid or str(uuid.uuid4()), "patient": self.patient.pk, "motif": "Fièvre",
                "ticket_numero": (ticket or self.ticket()).numero,
                "modifie_le": (modifie_le or timezone.now()).isoformat(), **extra}

    def synchroniser(self, *elements):
        return self.client.post("/api/consultations/synchroniser/", {"consultations": list(elements)}, format="json")

    def test_creation_hors_ligne_puis_synchronisation(self):
        from consultations.models import SuiviConsultation
        element = self.element(date_reelle=(timezone.now() - timedelta(hours=5)).isoformat())
        r = self.synchroniser(element)
        self.assertEqual(r.data["resultats"][0]["statut"], "cree")
        suivi = SuiviConsultation.objects.get(uuid=element["uuid"])
        self.assertTrue(suivi.hors_ligne)
        self.assertIsNotNone(suivi.synchronise_le)

    def test_renvoi_du_meme_lot_sans_doublon_ni_conflit(self):
        from consultations.models import ConflitSync, SuiviConsultation
        element = self.element()
        self.synchroniser(element)
        r = self.synchroniser(element)
        self.assertEqual(r.data["resultats"][0]["statut"], "ignore")
        self.assertEqual(SuiviConsultation.objects.filter(uuid=element["uuid"]).count(), 1)
        self.assertEqual(ConflitSync.objects.count(), 0)

    def test_version_appareil_plus_recente_gagne_rg12(self):
        from consultations.models import ConflitSync, SuiviConsultation
        ticket = self.ticket()
        ancien = self.element(ticket=ticket, modifie_le=timezone.now() - timedelta(hours=2))
        self.synchroniser(ancien)
        recent = {**ancien, "motif": "Toux", "modifie_le": timezone.now().isoformat()}
        r = self.synchroniser(recent)
        self.assertEqual(r.data["resultats"][0]["statut"], "mis_a_jour")
        self.assertEqual(SuiviConsultation.objects.get(uuid=ancien["uuid"]).consultation.motif, "Toux")
        self.assertEqual(ConflitSync.objects.count(), 1)

    def test_version_serveur_plus_recente_conservee_rg12(self):
        from consultations.models import ConflitSync, SuiviConsultation
        ticket = self.ticket()
        recent = self.element(ticket=ticket)
        self.synchroniser(recent)
        ancien = {**recent, "motif": "Autre", "modifie_le": (timezone.now() - timedelta(days=1)).isoformat()}
        r = self.synchroniser(ancien)
        self.assertEqual(r.data["resultats"][0]["statut"], "ignore")
        self.assertEqual(SuiviConsultation.objects.get(uuid=recent["uuid"]).consultation.motif, "Fièvre")
        self.assertEqual(ConflitSync.objects.count(), 1)

    def test_consultation_validee_non_ecrasee_rg10(self):
        from consultations.models import SuiviConsultation
        ticket = self.ticket()
        element = self.element(ticket=ticket, modifie_le=timezone.now() - timedelta(hours=3))
        self.synchroniser(element)
        id_ = SuiviConsultation.objects.get(uuid=element["uuid"]).consultation_id
        self.client.post(f"/api/consultations/{id_}/valider/")
        r = self.synchroniser({**element, "motif": "Modifié", "modifie_le": timezone.now().isoformat()})
        self.assertEqual(r.data["resultats"][0]["statut"], "ignore")

    def test_erreur_sur_un_element_n_arrete_pas_le_lot(self):
        bon = self.element()
        mauvais = self.element(ticket=self.ticket())
        mauvais["ticket_numero"] = "T-INCONNU"
        r = self.synchroniser(mauvais, bon)
        self.assertEqual([x["statut"] for x in r.data["resultats"]], ["erreur", "cree"])

    def test_conflits_visibles_par_le_responsable_seulement(self):
        self.assertEqual(self.client.get("/api/conflits/").status_code, 403)
        self.client.force_authenticate(creer_utilisateur("Responsable"))
        self.assertEqual(self.client.get("/api/conflits/").status_code, 200)

    def test_lot_invalide(self):
        r = self.client.post("/api/consultations/synchroniser/", {"consultations": "x"}, format="json")
        self.assertEqual(r.status_code, 400)
