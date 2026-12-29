from datetime import date

from django.contrib.auth.models import Group, User
from rest_framework.test import APITestCase

from audit.models import JournalAudit
from caisse.models import Tarif
from patients.models import Patient


def creer_utilisateur(role, nom="u"):
    """Compte de test avec un rôle (les groupes sont créés par la migration de utilisateurs)."""
    utilisateur = User.objects.create_user(f"{nom}_{role}".replace(" ", "_"), password="x")
    utilisateur.groups.add(Group.objects.get_or_create(name=role)[0])
    return utilisateur


def creer_patient(nom="Diarra", naissance=date(1994, 3, 12), tel="76123456", age=None):
    return Patient.objects.create(nom=nom, prenom="Fatoumata", date_naissance=naissance, age=age,
                                  sexe="F", telephone=tel, quartier="Missabougou")


class TicketTests(APITestCase):
    """US12 : création d'un ticket avec le tarif RG04."""

    def setUp(self):
        self.accueil = creer_utilisateur("Agent d'accueil")
        self.client.force_authenticate(self.accueil)
        self.adulte = creer_patient()
        self.enfant = creer_patient("Keita", date(2024, 1, 1), "70000001")

    def ticket(self, patient, service="CONSULTATION"):
        return self.client.post("/api/tickets/", {"patient": patient.pk, "service": service}, format="json")

    def test_tarifs_rg04(self):
        self.assertEqual(self.ticket(self.adulte).data["montant_applique"], 1000)
        self.assertEqual(self.ticket(self.enfant).data["montant_applique"], 500)
        self.assertEqual(self.ticket(self.adulte, "CPN").data["montant_applique"], 500)

    def test_age_saisi_sans_date_de_naissance(self):
        enfant = creer_patient("Sow", None, "70000002", age=3)
        self.assertEqual(self.ticket(enfant).data["montant_applique"], 500)

    def test_vaccination_gratuite_deja_payee(self):
        r = self.ticket(self.adulte, "VACCINATION")
        self.assertEqual((r.data["montant_applique"], r.data["statut"]), (0, "PAYE"))

    def test_numero_de_ticket_et_statut_initial(self):
        r = self.ticket(self.adulte)
        self.assertEqual(r.status_code, 201)
        self.assertTrue(r.data["numero"].startswith("T-"))
        self.assertEqual(r.data["statut"], "EN_ATTENTE")

    def test_montant_conserve_si_tarif_change(self):
        ticket = self.ticket(self.adulte).data
        Tarif.objects.filter(categorie="CONSULTATION_ADULTE").update(montant=2000)
        self.assertEqual(self.client.get(f"/api/tickets/{ticket['id']}/").data["montant_applique"], 1000)

    def test_creation_tracee_dans_le_journal(self):
        self.ticket(self.adulte)
        journal = JournalAudit.objects.get(action="CREATION_TICKET")
        self.assertEqual(journal.utilisateur, self.accueil)

    def test_filtres_de_la_liste(self):
        self.ticket(self.adulte)
        self.ticket(self.enfant)
        r = self.client.get(f"/api/tickets/?patient={self.enfant.pk}&statut=EN_ATTENTE")
        self.assertEqual(len(r.data), 1)

    def test_roles_autorises(self):
        for role, attendu in [("Caissier", 201), ("Infirmier", 403), ("Pharmacien", 403)]:
            self.client.force_authenticate(creer_utilisateur(role))
            self.assertEqual(self.ticket(self.adulte).status_code, attendu, role)

    def test_utilisateur_non_connecte_refuse(self):
        self.client.force_authenticate(None)
        self.assertIn(self.ticket(self.adulte).status_code, (401, 403))


class PaiementTests(APITestCase):
    """US13 : paiement d'un ticket (espèces uniquement par défaut)."""

    def setUp(self):
        self.caissier = creer_utilisateur("Caissier")
        self.client.force_authenticate(self.caissier)
        self.patient = creer_patient()

    def ticket(self):
        return self.client.post("/api/tickets/", {"patient": self.patient.pk, "service": "CONSULTATION"}, format="json").data

    def payer(self, ticket, **corps):
        corps.setdefault("montant", 1000)
        corps.setdefault("mode", "ESPECES")
        return self.client.post(f"/api/tickets/{ticket['id']}/payer/", corps, format="json")

    def test_paiement_especes(self):
        r = self.payer(self.ticket())
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["statut"], "PAYE")
        self.assertEqual(r.data["paiements"][0]["recu_par"], self.caissier.pk)

    def test_paiement_trace_dans_le_journal(self):
        self.payer(self.ticket())
        self.assertEqual(JournalAudit.objects.filter(action="PAIEMENT_TICKET", utilisateur=self.caissier).count(), 1)

    def test_montant_incorrect_refuse(self):
        self.assertEqual(self.payer(self.ticket(), montant=500).status_code, 400)

    def test_ticket_deja_paye_refuse(self):
        ticket = self.ticket()
        self.assertEqual(self.payer(ticket).status_code, 201)
        self.assertEqual(self.payer(ticket).status_code, 400)

    def test_seul_le_caissier_encaisse(self):
        ticket = self.ticket()
        self.client.force_authenticate(creer_utilisateur("Agent d'accueil"))
        self.assertEqual(self.payer(ticket).status_code, 403)

    def test_mobile_money_refuse_par_defaut(self):
        r = self.payer(self.ticket(), mode="MOBILE_MONEY", reference_transaction="OM1")
        self.assertEqual(r.status_code, 400)

    def test_reference_mobile_money_unique_rg08_quand_active(self):
        from django.test import override_settings
        with override_settings(SIRASANTE_MOBILE_MONEY_ACTIF=True):
            t1, t2 = self.ticket(), self.ticket()
            corps = {"mode": "MOBILE_MONEY", "reference_transaction": "om-123"}
            self.assertEqual(self.payer(t1, **corps).status_code, 201)
            self.assertEqual(self.payer(t2, **corps).status_code, 400)


class UrgenceTests(APITestCase):
    """US14 : gestion des urgences avec paiement différé."""

    def setUp(self):
        self.medecin = creer_utilisateur("Médecin")
        self.patient = creer_patient()

    def ticket(self, **corps):
        corps.setdefault("patient", self.patient.pk)
        corps.setdefault("service", "CONSULTATION")
        return self.client.post("/api/tickets/", corps, format="json")

    def test_medecin_declare_urgence_en_paiement_differe(self):
        self.client.force_authenticate(self.medecin)
        r = self.ticket(urgence=True)
        self.assertEqual(r.status_code, 201)
        self.assertEqual((r.data["statut"], r.data["urgence"]), ("DIFFERE", True))

    def test_urgence_tracee_dans_le_journal(self):
        self.client.force_authenticate(self.medecin)
        self.ticket(urgence=True)
        journal = JournalAudit.objects.get(action="CREATION_TICKET_URGENCE")
        self.assertEqual(journal.utilisateur, self.medecin)

    def test_seul_le_medecin_declare_urgence(self):
        for role in ("Agent d'accueil", "Caissier", "Infirmier", "Pharmacien"):
            self.client.force_authenticate(creer_utilisateur(role))
            self.assertEqual(self.ticket(urgence=True).status_code, 403, role)

    def test_autres_ecritures_de_vrai_ne_contournent_pas(self):
        self.client.force_authenticate(creer_utilisateur("Agent d'accueil"))
        for valeur in (True, 1, "1", "true", "on", "t", "y", "yes"):
            self.assertEqual(self.ticket(urgence=valeur).status_code, 403, valeur)

    def test_ticket_ordinaire_sans_urgence_inchange(self):
        self.client.force_authenticate(creer_utilisateur("Agent d'accueil"))
        r = self.ticket(urgence=False)
        self.assertEqual(r.status_code, 201)
        self.assertEqual((r.data["statut"], r.data["urgence"]), ("EN_ATTENTE", False))

    def test_ticket_urgent_paye_plus_tard_par_le_caissier(self):
        self.client.force_authenticate(self.medecin)
        ticket = self.ticket(urgence=True).data
        self.client.force_authenticate(creer_utilisateur("Caissier"))
        r = self.client.post(
            f"/api/tickets/{ticket['id']}/payer/",
            {"montant": ticket["montant_applique"], "mode": "ESPECES"},
            format="json",
        )
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["statut"], "PAYE")
