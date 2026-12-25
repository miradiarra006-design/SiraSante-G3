from django.contrib.auth.models import Group, User
from rest_framework.test import APITestCase

from .models import Medicament, Fournisseur, Commande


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
