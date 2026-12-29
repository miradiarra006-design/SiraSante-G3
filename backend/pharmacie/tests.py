from datetime import timedelta

from django.contrib.auth.models import Group, User
from django.utils import timezone

from rest_framework.exceptions import ValidationError
from rest_framework.test import APITestCase

from audit.models import JournalAudit

from patients.models import Patient, Visite, Consultation, Prescription

from .services import (
    prelever_stock_fefo,
    enregistrer_delivrance,
)

from .models import (
    Medicament,
    Fournisseur,
    Commande,
    LigneCommande,
    ReceptionCommande,
    LigneReception,
    StockMedicament,
    LotMedicament,
    LigneLotReception,
    Delivrance,
    LigneDelivrance,
    LigneLotDelivrance,
)


def creer_utilisateur(role, nom="test"):
    utilisateur = User.objects.create_user(
        username=f"{nom}_{role}".replace(" ", "_"),
        password="x",
    )
    groupe, _ = Group.objects.get_or_create(name=role)
    utilisateur.groups.add(groupe)
    return utilisateur


class PharmacieTests(APITestCase):

    def setUp(self):
        self.pharmacien = creer_utilisateur("Pharmacien")
        self.client.force_authenticate(self.pharmacien)

        self.fournisseur = Fournisseur.objects.create(
            nom="Pharma Mali",
            telephone="76123456",
            adresse="Bamako",
            email="contact@pharmamali.ml",
        )

        self.medicament = Medicament.objects.create(
            code="MED001",
            nom="Paracétamol",
            dosage="500 mg",
            forme="COMPRIME",
            unite="comprimé",
        )

    # ==========================================
    # OUTILS DE CRÉATION
    # ==========================================

    def creer_commande_avec_ligne(self, quantite=100):
        commande = Commande.objects.create(
            fournisseur=self.fournisseur,
            cree_par=self.pharmacien,
        )

        ligne = LigneCommande.objects.create(
            commande=commande,
            medicament=self.medicament,
            quantite=quantite,
            prix_unitaire=50,
        )

        return commande, ligne

    def creer_donnees_reception(
        self,
        ligne,
        quantite,
        numero_lot="LOT-001",
        date_peremption="2027-12-31",
    ):
        return {
            "ligne_commande": ligne.pk,
            "lots": [
                {
                    "numero_lot": numero_lot,
                    "date_peremption": date_peremption,
                    "quantite_recue": quantite,
                }
            ],
        }

    def valider_commande(self, commande):
        """
        Valide une commande brouillon avant sa réception.
        """

        reponse = self.client.post(
            f"/api/pharmacie/commandes/{commande.pk}/valider/"
        )

        self.assertEqual(
            reponse.status_code,
            200,
            reponse.data,
        )

        commande.refresh_from_db()

        self.assertEqual(
            commande.statut,
            Commande.Statut.ENVOYEE,
        )

        return reponse

    # ==========================================
    # TESTS US08 : MÉDICAMENTS
    # ==========================================

    def test_enregistrer_medicament(self):
        reponse = self.client.post(
            "/api/pharmacie/medicaments/",
            {
                "code": "MED002",
                "nom": "Amoxicilline",
                "dosage": "500 mg",
                "forme": "GELULE",
                "unite": "gélule",
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 201)

        self.assertTrue(
            Medicament.objects.filter(code="MED002").exists()
        )

    def test_consulter_medicaments(self):
        reponse = self.client.get("/api/pharmacie/medicaments/")

        self.assertEqual(reponse.status_code, 200)
        self.assertEqual(len(reponse.data), 1)

    # ==========================================
    # TESTS US08 : FOURNISSEURS
    # ==========================================

    def test_enregistrer_fournisseur(self):
        reponse = self.client.post(
            "/api/pharmacie/fournisseurs/",
            {
                "nom": "Grossiste Santé",
                "telephone": "70112233",
                "adresse": "Sikasso",
                "email": "contact@grossiste.ml",
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 201)

        self.assertTrue(
            Fournisseur.objects.filter(
                nom="Grossiste Santé"
            ).exists()
        )

    # ==========================================
    # TESTS US08 : COMMANDES
    # ==========================================

    def test_creer_commande(self):
        reponse = self.client.post(
            "/api/pharmacie/commandes/",
            {
                "fournisseur": self.fournisseur.pk,
                "date_commande": "2026-12-25",
                "lignes": [
                    {
                        "medicament": self.medicament.pk,
                        "quantite": 100,
                        "prix_unitaire": 50,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 201)
        self.assertTrue(reponse.data["numero"].startswith("CMD-"))
        self.assertEqual(reponse.data["statut"], "BROUILLON")
        self.assertEqual(len(reponse.data["lignes"]), 1)

        commande = Commande.objects.get(pk=reponse.data["id"])

        self.assertEqual(
            commande.cree_par,
            self.pharmacien,
        )

    def test_commande_sans_ligne_refusee(self):
        reponse = self.client.post(
            "/api/pharmacie/commandes/",
            {
                "fournisseur": self.fournisseur.pk,
                "date_commande": "2026-12-25",
                "lignes": [],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)

    def test_consulter_commandes(self):
        commande = Commande.objects.create(
            fournisseur=self.fournisseur,
            cree_par=self.pharmacien,
        )

        reponse = self.client.get("/api/pharmacie/commandes/")

        self.assertEqual(reponse.status_code, 200)
        self.assertEqual(len(reponse.data), 1)
        self.assertEqual(reponse.data[0]["id"], commande.pk)

    def test_valider_commande(self):
        commande, ligne = self.creer_commande_avec_ligne()

        reponse = self.client.post(
            f"/api/pharmacie/commandes/{commande.pk}/valider/"
        )

        self.assertEqual(
            reponse.status_code,
            200,
            reponse.data,
        )

        commande.refresh_from_db()

        self.assertEqual(
            commande.statut,
            Commande.Statut.ENVOYEE,
        )

        self.assertTrue(
            JournalAudit.objects.filter(
                utilisateur=self.pharmacien,
                action="VALIDATION_COMMANDE",
            ).exists()
        )

    def test_refuser_validation_commande_sans_ligne(self):
        commande = Commande.objects.create(
            fournisseur=self.fournisseur,
            cree_par=self.pharmacien,
        )

        reponse = self.client.post(
            f"/api/pharmacie/commandes/{commande.pk}/valider/"
        )

        self.assertEqual(reponse.status_code, 400)

        commande.refresh_from_db()

        self.assertEqual(
            commande.statut,
            Commande.Statut.BROUILLON,
        )

    # ==========================================
    # TESTS US08 : AUTORISATIONS
    # ==========================================

    def test_pharmacien_autorise(self):
        reponse = self.client.get("/api/pharmacie/medicaments/")

        self.assertEqual(reponse.status_code, 200)

    def test_agent_accueil_refuse(self):
        utilisateur = creer_utilisateur("Agent d'accueil")
        self.client.force_authenticate(utilisateur)

        reponse = self.client.get("/api/pharmacie/medicaments/")

        self.assertEqual(reponse.status_code, 403)

    def test_utilisateur_non_connecte_refuse(self):
        self.client.force_authenticate(None)

        reponse = self.client.get("/api/pharmacie/medicaments/")

        self.assertIn(reponse.status_code, (401, 403))

    # ==========================================
    # TESTS US09 : RÉCEPTION DES COMMANDES
    # ==========================================

    def test_enregistrer_reception_partielle(self):
        commande, ligne = self.creer_commande_avec_ligne(100)

        self.valider_commande(commande)

        reponse = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "observation": "Première livraison",
                "lignes": [
                    self.creer_donnees_reception(ligne, 40),
                ],
            },
            format="json",
        )

        self.assertEqual(
            reponse.status_code,
            201,
            reponse.data,
        )

        commande.refresh_from_db()

        self.assertEqual(
            commande.statut,
            Commande.Statut.PARTIELLEMENT_RECUE,
        )

        stock = StockMedicament.objects.get(
            medicament=self.medicament
        )

        self.assertEqual(stock.quantite, 40)
        self.assertEqual(ReceptionCommande.objects.count(), 1)
        self.assertEqual(LigneReception.objects.count(), 1)

    def test_enregistrer_reception_totale(self):
        commande, ligne = self.creer_commande_avec_ligne(100)

        self.valider_commande(commande)

        premiere_reception = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "lignes": [
                    self.creer_donnees_reception(ligne, 40),
                ],
            },
            format="json",
        )

        self.assertEqual(
            premiere_reception.status_code,
            201,
            premiere_reception.data,
        )

        deuxieme_reception = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "lignes": [
                    self.creer_donnees_reception(ligne, 60),
                ],
            },
            format="json",
        )

        self.assertEqual(
            deuxieme_reception.status_code,
            201,
            deuxieme_reception.data,
        )

        commande.refresh_from_db()

        self.assertEqual(
            commande.statut,
            Commande.Statut.RECUE,
        )

        stock = StockMedicament.objects.get(
            medicament=self.medicament
        )

        self.assertEqual(stock.quantite, 100)

    def test_refuser_quantite_superieure_au_reste(self):
        commande, ligne = self.creer_commande_avec_ligne(100)

        self.valider_commande(commande)

        reponse = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "lignes": [
                    self.creer_donnees_reception(ligne, 150),
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)

        self.assertFalse(
            StockMedicament.objects.filter(
                medicament=self.medicament
            ).exists()
        )

        self.assertEqual(LotMedicament.objects.count(), 0)

    def test_refuser_reception_commande_brouillon(self):
        commande, ligne = self.creer_commande_avec_ligne(100)

        reponse = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "lignes": [
                    self.creer_donnees_reception(ligne, 40),
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)

        commande.refresh_from_db()

        self.assertEqual(
            commande.statut,
            Commande.Statut.BROUILLON,
        )

        self.assertEqual(ReceptionCommande.objects.count(), 0)
        self.assertEqual(LotMedicament.objects.count(), 0)

    def test_consulter_stock(self):
        StockMedicament.objects.create(
            medicament=self.medicament,
            quantite=75,
        )

        reponse = self.client.get("/api/pharmacie/stock/")

        self.assertEqual(reponse.status_code, 200)
        self.assertEqual(len(reponse.data), 1)
        self.assertEqual(reponse.data[0]["quantite"], 75)

        self.assertEqual(
            reponse.data[0]["medicament_nom"],
            self.medicament.nom,
        )

    # ==========================================
    # TESTS US10 : GESTION DES LOTS
    # ==========================================

    def test_receptions_meme_lot_regroupees(self):
        commande, ligne = self.creer_commande_avec_ligne(100)

        self.valider_commande(commande)

        for quantite in [20, 30]:
            reponse = self.client.post(
                "/api/pharmacie/receptions/",
                {
                    "commande": commande.pk,
                    "lignes": [
                        self.creer_donnees_reception(
                            ligne,
                            quantite,
                        ),
                    ],
                },
                format="json",
            )

            self.assertEqual(
                reponse.status_code,
                201,
                reponse.data,
            )

        lot = LotMedicament.objects.get(
            medicament=self.medicament,
            numero_lot="LOT-001",
        )

        self.assertEqual(lot.quantite_initiale, 50)
        self.assertEqual(lot.quantite_restante, 50)

        self.assertEqual(LigneLotReception.objects.count(), 2)

        stock = StockMedicament.objects.get(
            medicament=self.medicament
        )

        self.assertEqual(stock.quantite, 50)

    def test_refuser_lot_deja_perime(self):
        commande, ligne = self.creer_commande_avec_ligne(100)

        self.valider_commande(commande)

        reponse = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "lignes": [
                    self.creer_donnees_reception(
                        ligne,
                        20,
                        date_peremption="2026-12-26",
                    ),
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)
        self.assertEqual(LotMedicament.objects.count(), 0)
        self.assertEqual(ReceptionCommande.objects.count(), 0)

    def test_refuser_meme_lot_avec_date_differente(self):
        commande, ligne = self.creer_commande_avec_ligne(100)

        self.valider_commande(commande)

        premiere = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "lignes": [
                    self.creer_donnees_reception(ligne, 20),
                ],
            },
            format="json",
        )

        self.assertEqual(
            premiere.status_code,
            201,
            premiere.data,
        )

        deuxieme = self.client.post(
            "/api/pharmacie/receptions/",
            {
                "commande": commande.pk,
                "lignes": [
                    self.creer_donnees_reception(
                        ligne,
                        20,
                        date_peremption="2028-12-31",
                    ),
                ],
            },
            format="json",
        )

        self.assertEqual(deuxieme.status_code, 400)

        lot = LotMedicament.objects.get(
            medicament=self.medicament,
            numero_lot="LOT-001",
        )

        self.assertEqual(lot.quantite_initiale, 20)
        self.assertEqual(lot.quantite_restante, 20)

        self.assertEqual(LigneLotReception.objects.count(), 1)

    # ==========================================
    # TESTS US10 : PRÉLÈVEMENT FEFO
    # ==========================================

    def creer_lot_stock(
        self,
        numero_lot,
        date_peremption,
        quantite,
    ):
        lot = LotMedicament.objects.create(
            medicament=self.medicament,
            numero_lot=numero_lot,
            date_peremption=date_peremption,
            quantite_initiale=quantite,
            quantite_restante=quantite,
        )

        stock, _ = StockMedicament.objects.get_or_create(
            medicament=self.medicament,
            defaults={"quantite": 0},
        )

        stock.quantite += quantite
        stock.save()

        return lot

    def creer_patient(self):
        return Patient.objects.create(
            nom="Traore",
            prenom="Aminata",
            sexe="F",
            telephone="76112233",
            quartier="Bamako",
        )

    def creer_prescription(self, patient):
        visite = Visite.objects.create(
            patient=patient,
            utilisateur=self.pharmacien,
            date_reelle=timezone.now(),
            service="Consultation",
            urgence=False,
            statut="TERMINEE",
        )

        consultation = Consultation.objects.create(
            visite=visite,
            utilisateur=self.pharmacien,
            motif="Fièvre",
            statut="TERMINEE",
        )

        return Prescription.objects.create(
        consultation=consultation,
        date=timezone.now(),
        )

    def test_prelevement_fefo_utilise_le_lot_le_plus_proche(self):
        aujourd_hui = timezone.localdate()

        lot_ancien = self.creer_lot_stock(
            "LOT-001",
            aujourd_hui + timedelta(days=10),
            20,
        )

        lot_recent = self.creer_lot_stock(
            "LOT-002",
            aujourd_hui + timedelta(days=30),
            30,
        )

        resultat = prelever_stock_fefo(
            self.medicament.pk,
            15,
        )

        lot_ancien.refresh_from_db()
        lot_recent.refresh_from_db()

        self.assertEqual(len(resultat), 1)
        self.assertEqual(resultat[0]["numero_lot"], "LOT-001")
        self.assertEqual(resultat[0]["quantite_prelevee"], 15)

        self.assertEqual(lot_ancien.quantite_restante, 5)
        self.assertEqual(lot_recent.quantite_restante, 30)

        stock = StockMedicament.objects.get(
            medicament=self.medicament
        )

        self.assertEqual(stock.quantite, 35)

    def test_prelevement_fefo_passe_au_lot_suivant(self):
        aujourd_hui = timezone.localdate()

        lot_ancien = self.creer_lot_stock(
            "LOT-001",
            aujourd_hui + timedelta(days=10),
            10,
        )

        lot_recent = self.creer_lot_stock(
            "LOT-002",
            aujourd_hui + timedelta(days=30),
            20,
        )

        resultat = prelever_stock_fefo(
            self.medicament.pk,
            15,
        )

        lot_ancien.refresh_from_db()
        lot_recent.refresh_from_db()

        self.assertEqual(len(resultat), 2)
        self.assertEqual(resultat[0]["numero_lot"], "LOT-001")
        self.assertEqual(resultat[0]["quantite_prelevee"], 10)
        self.assertEqual(resultat[1]["numero_lot"], "LOT-002")
        self.assertEqual(resultat[1]["quantite_prelevee"], 5)

        self.assertEqual(lot_ancien.quantite_restante, 0)
        self.assertEqual(lot_recent.quantite_restante, 15)

    def test_prelevement_fefo_exclut_les_lots_perimes(self):
        aujourd_hui = timezone.localdate()

        lot_perime = self.creer_lot_stock(
            "LOT-PERIME",
            aujourd_hui - timedelta(days=1),
            20,
        )

        lot_valide = self.creer_lot_stock(
            "LOT-VALIDE",
            aujourd_hui + timedelta(days=30),
            10,
        )

        with self.assertRaises(ValidationError):
            prelever_stock_fefo(
                self.medicament.pk,
                15,
            )

        lot_perime.refresh_from_db()
        lot_valide.refresh_from_db()

        self.assertEqual(lot_perime.quantite_restante, 20)
        self.assertEqual(lot_valide.quantite_restante, 10)

        stock = StockMedicament.objects.get(
            medicament=self.medicament
        )

        self.assertEqual(stock.quantite, 30)

    def test_prelevement_fefo_accepte_lot_perimant_aujourdhui(self):
        aujourd_hui = timezone.localdate()

        lot = self.creer_lot_stock(
            "LOT-AUJOURDHUI",
            aujourd_hui,
            20,
        )

        resultat = prelever_stock_fefo(
            self.medicament.pk,
            5,
        )

        lot.refresh_from_db()

        self.assertEqual(len(resultat), 1)
        self.assertEqual(
            resultat[0]["numero_lot"],
            "LOT-AUJOURDHUI",
        )
        self.assertEqual(lot.quantite_restante, 15)

    def test_prelevement_fefo_refuse_quantite_nulle(self):
        self.creer_lot_stock(
            "LOT-001",
            timezone.localdate() + timedelta(days=10),
            20,
        )

        with self.assertRaises(ValidationError):
            prelever_stock_fefo(
                self.medicament.pk,
                0,
            )

    def test_prelevement_fefo_refuse_medicament_inexistant(self):
        with self.assertRaises(ValidationError):
            prelever_stock_fefo(
                999999,
                5,
            )

    # ==========================================
    # TESTS API : PRÉLÈVEMENT FEFO
    # US10
    # ==========================================

    def test_api_prelevement_fefo_reussi(self):
        aujourd_hui = timezone.localdate()

        self.creer_lot_stock(
            "LOT-001",
            aujourd_hui + timedelta(days=10),
            20,
        )

        self.creer_lot_stock(
            "LOT-002",
            aujourd_hui + timedelta(days=30),
            30,
        )

        reponse = self.client.post(
            "/api/pharmacie/prelevements/",
            {
                "medicament_id": self.medicament.pk,
                "quantite": 15,
            },
            format="json",
        )

        self.assertEqual(
            reponse.status_code,
            200,
            reponse.data,
        )

        self.assertEqual(reponse.data["quantite_prelevee"], 15)
        self.assertEqual(len(reponse.data["lots_preleves"]), 1)

        self.assertEqual(
            reponse.data["lots_preleves"][0]["numero_lot"],
            "LOT-001",
        )

    def test_api_prelevement_fefo_refuse_quantite_invalide(self):
        reponse = self.client.post(
            "/api/pharmacie/prelevements/",
            {
                "medicament_id": self.medicament.pk,
                "quantite": 0,
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)

    def test_api_prelevement_fefo_refuse_agent_accueil(self):
        utilisateur = creer_utilisateur("Agent d'accueil")
        self.client.force_authenticate(utilisateur)

        reponse = self.client.post(
            "/api/pharmacie/prelevements/",
            {
                "medicament_id": self.medicament.pk,
                "quantite": 5,
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 403)
        # ==========================================
    # TESTS US11 : DÉLIVRANCE DES MÉDICAMENTS
    # ==========================================

    def test_api_delivrance_sans_prescription_et_prelevement_fefo(self):
        aujourd_hui = timezone.localdate()

        lot1 = self.creer_lot_stock(
            "LOT-DEL-001",
            aujourd_hui + timedelta(days=10),
            20,
        )

        lot2 = self.creer_lot_stock(
            "LOT-DEL-002",
            aujourd_hui + timedelta(days=30),
            30,
        )

        patient = self.creer_patient()

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "lignes": [
                    {
                        "medicament": self.medicament.pk,
                        "quantite": 15,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 201, reponse.data)
        self.assertEqual(Delivrance.objects.count(), 1)
        self.assertEqual(LigneDelivrance.objects.count(), 1)
        self.assertEqual(LigneLotDelivrance.objects.count(), 1)

        delivrance = Delivrance.objects.get()
        self.assertIsNone(delivrance.prescription)

        lot1.refresh_from_db()
        lot2.refresh_from_db()

        self.assertEqual(lot1.quantite_restante, 5)
        self.assertEqual(lot2.quantite_restante, 30)

        stock = StockMedicament.objects.get(medicament=self.medicament)
        self.assertEqual(stock.quantite, 35)

    def test_api_delivrance_avec_prescription(self):
        aujourd_hui = timezone.localdate()

        self.creer_lot_stock(
            "LOT-DEL-003",
            aujourd_hui + timedelta(days=20),
            50,
        )

        patient = self.creer_patient()
        prescription = self.creer_prescription(patient)

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "prescription": prescription.pk,
                "lignes": [
                    {
                        "medicament": self.medicament.pk,
                        "quantite": 10,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 201, reponse.data)

        delivrance = Delivrance.objects.get()
        self.assertEqual(delivrance.patient, patient)
        self.assertEqual(delivrance.prescription, prescription)
        self.assertEqual(delivrance.lignes.count(), 1)

    def test_api_delivrance_refuse_stock_insuffisant(self):
        aujourd_hui = timezone.localdate()

        lot = self.creer_lot_stock(
            "LOT-DEL-004",
            aujourd_hui + timedelta(days=20),
            5,
        )

        patient = self.creer_patient()

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "lignes": [
                    {
                        "medicament": self.medicament.pk,
                        "quantite": 10,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)
        self.assertEqual(Delivrance.objects.count(), 0)
        self.assertEqual(LigneDelivrance.objects.count(), 0)
        self.assertEqual(LigneLotDelivrance.objects.count(), 0)

        lot.refresh_from_db()
        self.assertEqual(lot.quantite_restante, 5)

        stock = StockMedicament.objects.get(
            medicament=self.medicament
        )
        self.assertEqual(stock.quantite, 5)

    def test_api_delivrance_refuse_prescription_autre_patient(self):
        aujourd_hui = timezone.localdate()

        self.creer_lot_stock(
            "LOT-DEL-005",
            aujourd_hui + timedelta(days=20),
            50,
        )

        patient = self.creer_patient()
        autre_patient = Patient.objects.create(
            nom="Diallo",
            prenom="Mariam",
            sexe="F",
            telephone="70112233",
            quartier="Bamako",
        )

        prescription = self.creer_prescription(autre_patient)

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "prescription": prescription.pk,
                "lignes": [
                    {
                        "medicament": self.medicament.pk,
                        "quantite": 10,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)
        self.assertEqual(Delivrance.objects.count(), 0)

        stock = StockMedicament.objects.get(
            medicament=self.medicament
        )
        self.assertEqual(stock.quantite, 50)

    def test_api_delivrance_refuse_agent_accueil(self):
        utilisateur = creer_utilisateur("Agent d'accueil")
        self.client.force_authenticate(utilisateur)

        patient = self.creer_patient()

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "lignes": [
                    {
                        "medicament": self.medicament.pk,
                        "quantite": 5,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 403)
        self.assertEqual(Delivrance.objects.count(), 0)

    def test_api_delivrance_refuse_lignes_vides(self):
        patient = self.creer_patient()

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "lignes": [],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)
        self.assertEqual(Delivrance.objects.count(), 0)

    def test_api_delivrance_refuse_quantite_zero(self):
        patient = self.creer_patient()

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "lignes": [
                    {
                        "medicament": self.medicament.pk,
                        "quantite": 0,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)
        self.assertEqual(Delivrance.objects.count(), 0)

    def test_api_delivrance_refuse_medicament_inexistant(self):
        patient = self.creer_patient()

        reponse = self.client.post(
            "/api/pharmacie/delivrances/",
            {
                "patient": patient.pk,
                "lignes": [
                    {
                        "medicament": 999999,
                        "quantite": 5,
                    }
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 400)
        self.assertEqual(Delivrance.objects.count(), 0)