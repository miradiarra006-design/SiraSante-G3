
from datetime import date
from django.contrib.auth.models import Group, User
from django.test import override_settings

from rest_framework.test import APITestCase

from audit.models import JournalAudit

from caisse.models import (
    Tarif,
    SessionCaisse,
    MouvementCaisse,
    Paiement,


)

from patients.models import Patient


def creer_utilisateur(role, nom="u"):

    utilisateur = User.objects.create_user(
        f"{nom}_{role}".replace(" ", "_"),
        password="x"
    )

    utilisateur.groups.add(
        Group.objects.get_or_create(name=role)[0]
    )

    return utilisateur


def creer_patient(
    nom="Diarra",
    naissance=date(1994, 3, 12),
    tel="76123456",
    age=None
):

    return Patient.objects.create(
        nom=nom,
        prenom="Fatoumata",
        date_naissance=naissance,
        age=age,
        sexe="F",
        telephone=tel,
        quartier="Missabougou"
    )


class TicketTests(APITestCase):

    def setUp(self):

        self.accueil = creer_utilisateur("Agent d'accueil")

        self.client.force_authenticate(self.accueil)

        self.adulte = creer_patient()

        self.enfant = creer_patient(
            "Keita",
            date(2024, 1, 1),
            "70000001"
        )

    def ticket(self, patient, service="CONSULTATION"):

        return self.client.post(
            "/api/tickets/",
            {
                "patient": patient.pk,
                "service": service
            },
            format="json"
        )

    def test_tarifs_rg04(self):

        self.assertEqual(
            self.ticket(self.adulte).data["montant_applique"],
            1000
        )

        self.assertEqual(
            self.ticket(self.enfant).data["montant_applique"],
            500
        )

        self.assertEqual(
            self.ticket(self.adulte, "CPN").data["montant_applique"],
            500
        )

    def test_age_saisi_sans_date_de_naissance(self):

        enfant = creer_patient(
            "Sow",
            None,
            "70000002",
            age=3
        )

        self.assertEqual(
            self.ticket(enfant).data["montant_applique"],
            500
        )

    def test_vaccination_gratuite_deja_payee(self):

        r = self.ticket(self.adulte, "VACCINATION")

        self.assertEqual(
            (r.data["montant_applique"], r.data["statut"]),
            (0, "PAYE")
        )

    def test_numero_de_ticket_et_statut_initial(self):

        r = self.ticket(self.adulte)

        self.assertEqual(r.status_code, 201)

        self.assertTrue(r.data["numero"].startswith("T-"))

        self.assertEqual(r.data["statut"], "EN_ATTENTE")

    def test_montant_conserve_si_tarif_change(self):

        ticket = self.ticket(self.adulte).data

        Tarif.objects.filter(
            categorie="CONSULTATION_ADULTE"
        ).update(montant=2000)

        self.assertEqual(
            self.client.get(
                f"/api/tickets/{ticket['id']}/"
            ).data["montant_applique"],
            1000
        )

    def test_creation_tracee_dans_le_journal(self):

        self.ticket(self.adulte)

        journal = JournalAudit.objects.get(
            action="CREATION_TICKET"
        )

        self.assertEqual(journal.utilisateur, self.accueil)

    def test_filtres_de_la_liste(self):

        self.ticket(self.adulte)

        self.ticket(self.enfant)

        r = self.client.get(
            f"/api/tickets/?patient={self.enfant.pk}&statut=EN_ATTENTE"
        )

        self.assertEqual(len(r.data), 1)

    def test_roles_autorises(self):

        for role, attendu in [
            ("Caissier", 201),
            ("Infirmier", 403),
            ("Pharmacien", 403)
        ]:

            self.client.force_authenticate(
                creer_utilisateur(role)
            )

            self.assertEqual(
                self.ticket(self.adulte).status_code,
                attendu,
                role
            )

    def test_utilisateur_non_connecte_refuse(self):

        self.client.force_authenticate(None)

        self.assertIn(
            self.ticket(self.adulte).status_code,
            (401, 403)
        )


class PaiementTests(APITestCase):

    def setUp(self):

        self.caissier = creer_utilisateur("Caissier")

        self.client.force_authenticate(self.caissier)

        self.patient = creer_patient()

        # Une session ouverte est nécessaire pour les paiements en espèces.
        self.session = SessionCaisse.objects.create(
            dateOuverture=__import__("django").utils.timezone.now(),
            soldeInitial=50000,
            totalEntrees=0,
            totalSorties=0,
            soldeFinalTheorique=50000,
            statut=SessionCaisse.Statut.OUVERTE
        )

    def ticket(self):

        return self.client.post(
            "/api/tickets/",
            {
                "patient": self.patient.pk,
                "service": "CONSULTATION"
            },
            format="json"
        ).data

    def payer(self, ticket, **corps):

        corps.setdefault("montant", 1000)

        corps.setdefault("mode", "ESPECES")

        return self.client.post(
            f"/api/tickets/{ticket['id']}/payer/",
            corps,
            format="json"
        )

    def test_paiement_especes(self):

        r = self.payer(self.ticket())

        self.assertEqual(r.status_code, 201)

        self.assertEqual(r.data["statut"], "PAYE")

        self.assertEqual(
            r.data["paiements"][0]["recu_par"],
            self.caissier.pk
        )

        self.session.refresh_from_db()

        self.assertEqual(self.session.totalEntrees, 1000)

        self.assertEqual(self.session.soldeFinalTheorique, 51000)

    def test_paiement_cree_entree_automatique(self):

        ticket = self.ticket()

        self.payer(ticket)

        mouvement = MouvementCaisse.objects.get(
            type=MouvementCaisse.Type.ENTREE
        )

        self.assertEqual(mouvement.montant, 1000)

        self.assertIsNotNone(mouvement.paiement)

    def test_paiement_trace_dans_le_journal(self):

        self.payer(self.ticket())

        self.assertEqual(
            JournalAudit.objects.filter(
                action="PAIEMENT_TICKET",
                utilisateur=self.caissier
            ).count(),
            1
        )

    def test_montant_incorrect_refuse(self):

        self.assertEqual(
            self.payer(
                self.ticket(),
                montant=500
            ).status_code,
            400
        )

    def test_ticket_deja_paye_refuse(self):

        ticket = self.ticket()

        self.assertEqual(
            self.payer(ticket).status_code,
            201
        )

        self.assertEqual(
            self.payer(ticket).status_code,
            400
        )

    def test_seul_le_caissier_encaisse(self):

        ticket = self.ticket()

        self.client.force_authenticate(
            creer_utilisateur("Agent d'accueil")
        )

        self.assertEqual(
            self.payer(ticket).status_code,
            403
        )

    def test_mobile_money_refuse_par_defaut(self):

        r = self.payer(
            self.ticket(),
            mode="MOBILE_MONEY",
            reference_transaction="OM1"
        )

        self.assertEqual(r.status_code, 400)

    @override_settings(SIRASANTE_MOBILE_MONEY_ACTIF=True)
    def test_reference_mobile_money_unique_rg08_quand_active(self):

        t1 = self.ticket()

        t2 = self.ticket()

        corps = {
            "mode": "MOBILE_MONEY",
            "reference_transaction": "om-123"
        }

        self.assertEqual(
            self.payer(t1, **corps).status_code,
            201
        )

        self.assertEqual(
            self.payer(t2, **corps).status_code,
            400
        )

    def test_paiement_especes_refuse_si_caisse_fermee(self):

        self.session.statut = SessionCaisse.Statut.FERMEE

        self.session.save()

        r = self.payer(self.ticket())

        self.assertEqual(r.status_code, 404)


class SessionCaisseTests(APITestCase):

    def setUp(self):

        self.caissier = creer_utilisateur("Caissier")

        self.administrateur = creer_utilisateur("Administrateur")

        self.infirmier = creer_utilisateur("Infirmier")

        self.url = "/api/sessions/"

    def ouvrir_caisse(self, solde, utilisateur=None):

        if utilisateur:

            self.client.force_authenticate(utilisateur)

        return self.client.post(
            self.url,
            {"soldeInitial": solde},
            format="json"
        )

    def test_ouverture_avec_50000_fcfa(self):

        self.client.force_authenticate(self.caissier)

        response = self.ouvrir_caisse(50000)

        self.assertEqual(response.status_code, 201)

        self.assertEqual(response.data["soldeInitial"], 50000)

        self.assertEqual(response.data["totalEntrees"], 0)

        self.assertEqual(response.data["totalSorties"], 0)

        self.assertEqual(
            response.data["soldeFinalTheorique"],
            50000
        )

        self.assertEqual(response.data["statut"], "OUVERTE")

        self.assertIsNone(response.data["dateCloture"])

    def test_ouverture_avec_solde_zero(self):

        self.client.force_authenticate(self.caissier)

        response = self.ouvrir_caisse(0)

        self.assertEqual(response.status_code, 201)

        self.assertEqual(response.data["soldeInitial"], 0)

        self.assertEqual(
            response.data["soldeFinalTheorique"],
            0
        )

    def test_solde_initial_negatif_refuse(self):

        self.client.force_authenticate(self.caissier)

        response = self.ouvrir_caisse(-1000)

        self.assertEqual(response.status_code, 400)

        self.assertEqual(SessionCaisse.objects.count(), 0)

    def test_deuxieme_ouverture_refusee(self):

        self.client.force_authenticate(self.caissier)

        premiere = self.ouvrir_caisse(50000)

        self.assertEqual(premiere.status_code, 201)

        deuxieme = self.ouvrir_caisse(30000)

        self.assertEqual(deuxieme.status_code, 400)

        self.assertEqual(
            SessionCaisse.objects.filter(
                statut=SessionCaisse.Statut.OUVERTE
            ).count(),
            1
        )

    def test_caissier_peut_ouvrir(self):

        response = self.ouvrir_caisse(
            50000,
            self.caissier
        )

        self.assertEqual(response.status_code, 201)

    def test_administrateur_peut_ouvrir(self):

        response = self.ouvrir_caisse(
            50000,
            self.administrateur
        )

        self.assertEqual(response.status_code, 201)

    def test_infirmier_ne_peut_pas_ouvrir(self):

        response = self.ouvrir_caisse(
            50000,
            self.infirmier
        )

        self.assertEqual(response.status_code, 403)

        self.assertEqual(SessionCaisse.objects.count(), 0)

    def test_utilisateur_non_connecte_refuse(self):

        self.client.force_authenticate(None)

        response = self.client.post(
            self.url,
            {"soldeInitial": 50000},
            format="json"
        )

        self.assertIn(response.status_code, (401, 403))

    def test_ouverture_enregistree_dans_le_journal(self):

        self.client.force_authenticate(self.caissier)

        response = self.ouvrir_caisse(50000)

        self.assertEqual(response.status_code, 201)

        journal = JournalAudit.objects.get(
            action="OUVERTURE_CAISSE"
        )

        self.assertEqual(journal.utilisateur, self.caissier)

    def test_consultation_des_sessions(self):

        self.client.force_authenticate(self.caissier)

        self.ouvrir_caisse(50000)

        response = self.client.get(self.url)

        self.assertEqual(response.status_code, 200)

        self.assertEqual(len(response.data), 1)


class MouvementCaisseTests(APITestCase):

    def setUp(self):

        self.caissier = creer_utilisateur("Caissier")

        self.infirmier = creer_utilisateur("Infirmier")

        self.client.force_authenticate(self.caissier)

        response = self.client.post(
            "/api/sessions/",
            {"soldeInitial": 50000},
            format="json"
        )

        self.assertEqual(response.status_code, 201)

        self.session_id = response.data["id"]

        self.base_url = f"/api/sessions/{self.session_id}/"

    def test_enregistrer_une_entree(self):

        response = self.client.post(
            self.base_url + "entree/",
            {
                "montant": 10000,
                "motif": "Apport complémentaire"
            },
            format="json"
        )

        self.assertEqual(response.status_code, 201)

        self.assertEqual(response.data["type"], "ENTREE")

        session = SessionCaisse.objects.get(pk=self.session_id)

        self.assertEqual(session.totalEntrees, 10000)

        self.assertEqual(session.soldeFinalTheorique, 60000)

    def test_enregistrer_une_sortie(self):

        response = self.client.post(
            self.base_url + "sortie/",
            {
                "montant": 5000,
                "motif": "Achat de fournitures"
            },
            format="json"
        )

        self.assertEqual(response.status_code, 201)

        self.assertEqual(response.data["type"], "SORTIE")

        session = SessionCaisse.objects.get(pk=self.session_id)

        self.assertEqual(session.totalSorties, 5000)

        self.assertEqual(session.soldeFinalTheorique, 45000)

    def test_sortie_superieure_au_solde_refusee(self):

        response = self.client.post(
            self.base_url + "sortie/",
            {
                "montant": 60000,
                "motif": "Dépense"
            },
            format="json"
        )

        self.assertEqual(response.status_code, 400)

        session = SessionCaisse.objects.get(pk=self.session_id)

        self.assertEqual(session.totalSorties, 0)

    def test_montant_nul_refuse(self):

        response = self.client.post(
            self.base_url + "entree/",
            {
                "montant": 0,
                "motif": "Test"
            },
            format="json"
        )

        self.assertEqual(response.status_code, 400)

    def test_motif_obligatoire(self):

        response = self.client.post(
            self.base_url + "entree/",
            {"montant": 1000},
            format="json"
        )

        self.assertEqual(response.status_code, 400)

    def test_consulter_les_mouvements(self):

        self.client.post(
            self.base_url + "entree/",
            {
                "montant": 1000,
                "motif": "Entrée test"
            },
            format="json"
        )

        response = self.client.get(
            self.base_url + "mouvements/"
        )

        self.assertEqual(response.status_code, 200)

        self.assertEqual(len(response.data), 1)

    def test_entree_tracee_dans_le_journal(self):

        self.client.post(
            self.base_url + "entree/",
            {
                "montant": 1000,
                "motif": "Apport"
            },
            format="json"
        )

        self.assertTrue(
            JournalAudit.objects.filter(
                action="ENTREE_CAISSE"
            ).exists()
        )

    def test_sortie_tracee_dans_le_journal(self):

        self.client.post(
            self.base_url + "sortie/",
            {
                "montant": 1000,
                "motif": "Dépense"
            },
            format="json"
        )

        self.assertTrue(
            JournalAudit.objects.filter(
                action="SORTIE_CAISSE"
            ).exists()
        )

    def test_mouvement_refuse_si_caisse_fermee(self):

        self.client.post(
            self.base_url + "cloturer/",
            {"soldeFinalReel": 50000},
            format="json"
        )

        response = self.client.post(
            self.base_url + "entree/",
            {
                "montant": 1000,
                "motif": "Test"
            },
            format="json"
        )

        self.assertEqual(response.status_code, 400)

    def test_infirmier_ne_peut_pas_ajouter_entree(self):

        self.client.force_authenticate(self.infirmier)

        response = self.client.post(
            self.base_url + "entree/",
            {
                "montant": 1000,
                "motif": "Test"
            },
            format="json"
        )

        self.assertEqual(response.status_code, 403)


class ClotureCaisseTests(APITestCase):

    def setUp(self):

        self.caissier = creer_utilisateur("Caissier")

        self.client.force_authenticate(self.caissier)

        response = self.client.post(
            "/api/sessions/",
            {"soldeInitial": 50000},
            format="json"
        )

        self.session_id = response.data["id"]

        self.url = (
            f"/api/sessions/{self.session_id}/cloturer/"
        )

    def test_cloture_sans_ecart(self):

        response = self.client.post(
            self.url,
            {"soldeFinalReel": 50000},
            format="json"
        )

        self.assertEqual(response.status_code, 200)

        self.assertEqual(response.data["statut"], "FERMEE")

        self.assertEqual(response.data["ecart"], 0)

        self.assertIsNotNone(response.data["dateCloture"])

    def test_cloture_avec_ecart_et_motif(self):

        response = self.client.post(
            self.url,
            {
                "soldeFinalReel": 49000,
                "motifEcart": "Billet manquant"
            },
            format="json"
        )

        self.assertEqual(response.status_code, 200)

        self.assertEqual(response.data["ecart"], -1000)

        self.assertEqual(
            response.data["motifEcart"],
            "Billet manquant"
        )

    def test_cloture_avec_ecart_sans_motif_refusee(self):

        response = self.client.post(
            self.url,
            {"soldeFinalReel": 49000},
            format="json"
        )

        self.assertEqual(response.status_code, 400)

        session = SessionCaisse.objects.get(pk=self.session_id)

        self.assertEqual(session.statut, "OUVERTE")

    def test_cloture_montant_reel_negatif_refuse(self):

        response = self.client.post(
            self.url,
            {"soldeFinalReel": -100},
            format="json"
        )

        self.assertEqual(response.status_code, 400)

    def test_deuxieme_cloture_refusee(self):

        premiere = self.client.post(
            self.url,
            {"soldeFinalReel": 50000},
            format="json"
        )

        self.assertEqual(premiere.status_code, 200)

        deuxieme = self.client.post(
            self.url,
            {"soldeFinalReel": 50000},
            format="json"
        )

        self.assertEqual(deuxieme.status_code, 400)

    def test_calcul_solde_theorique_avant_cloture(self):

        session_url = f"/api/sessions/{self.session_id}/"

        self.client.post(
            session_url + "entree/",
            {
                "montant": 10000,
                "motif": "Apport"
            },
            format="json"
        )

        self.client.post(
            session_url + "sortie/",
            {
                "montant": 5000,
                "motif": "Dépense"
            },
            format="json"
        )

        response = self.client.post(
            self.url,
            {
                "soldeFinalReel": 55000
            },
            format="json"
        )

        self.assertEqual(response.status_code, 200)

        self.assertEqual(
            response.data["soldeFinalTheorique"],
            55000
        )

        self.assertEqual(response.data["ecart"], 0)

    def test_cloture_tracee_dans_le_journal(self):

        self.client.post(
            self.url,
            {"soldeFinalReel": 50000},
            format="json"
        )

        self.assertTrue(
            JournalAudit.objects.filter(
                action="CLOTURE_CAISSE"
            ).exists()
        )
