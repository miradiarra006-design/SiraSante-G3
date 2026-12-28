from django.contrib.auth.models import Group, User
from rest_framework.test import APITestCase

from .models import (
    Medicament,
    Fournisseur,
    Commande,
    LigneCommande,
    ReceptionCommande,
    LigneReception,
    StockMedicament,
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
    # OUTIL DE CRÉATION D'UNE COMMANDE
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

    def valider_commande(self, commande):
        reponse = self.client.post(
            f"/api/pharmacie/commandes/{commande.pk}/valider/"
        )

        self.assertEqual(
            reponse.status_code,
            200,
            reponse.data,
        )

    # ==========================================
    # OUTIL DE CRÉATION D'UN LOT DE RÉCEPTION
    # ==========================================

    def creer_lot_reception(
        self,
        ligne,
        numero_lot,
        quantite,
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
        self.assertEqual(commande.cree_par, self.pharmacien)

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
                    self.creer_lot_reception(
                        ligne,
                        "LOT001",
                        40,
                    )
                ],
            },
            format="json",
        )

        self.assertEqual(reponse.status_code, 201, reponse.data)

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
                    self.creer_lot_reception(
                        ligne,
                        "LOT002",
                        40,
                    )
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
                    self.creer_lot_reception(
                        ligne,
                        "LOT003",
                        60,
                    )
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
                    self.creer_lot_reception(
                        ligne,
                        "LOT004",
                        150,
                    )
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

    # ==========================================
    # TESTS US09 : CONSULTATION DU STOCK
    # ==========================================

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
