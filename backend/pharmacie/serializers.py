from rest_framework import serializers

from .models import (
    Medicament,
    Fournisseur,
    Commande,
    LigneCommande,
)


class MedicamentSerializer(serializers.ModelSerializer):

    class Meta:
        model = Medicament
        fields = [
            "id",
            "code",
            "nom",
            "dosage",
            "forme",
            "unite",
            "actif",
            "date_creation",
        ]

        read_only_fields = [
            "id",
            "date_creation",
        ]


class FournisseurSerializer(serializers.ModelSerializer):

    class Meta:
        model = Fournisseur
        fields = [
            "id",
            "nom",
            "telephone",
            "adresse",
            "email",
            "personne_contact",
            "actif",
            "date_creation",
        ]

        read_only_fields = [
            "id",
            "date_creation",
        ]


class LigneCommandeSerializer(serializers.ModelSerializer):

    medicament_nom = serializers.CharField(
        source="medicament.nom",
        read_only=True,
    )

    class Meta:
        model = LigneCommande
        fields = [
            "id",
            "medicament",
            "medicament_nom",
            "quantite",
            "prix_unitaire",
        ]

        read_only_fields = ["id"]


class CommandeSerializer(serializers.ModelSerializer):

    lignes = LigneCommandeSerializer(many=True)

    fournisseur_nom = serializers.CharField(
        source="fournisseur.nom",
        read_only=True,
    )

    cree_par_nom = serializers.CharField(
        source="cree_par.username",
        read_only=True,
    )

    class Meta:
        model = Commande
        fields = [
            "id",
            "numero",
            "fournisseur",
            "fournisseur_nom",
            "date_commande",
            "statut",
            "cree_par",
            "cree_par_nom",
            "date_creation",
            "lignes",
        ]

        read_only_fields = [
            "id",
            "numero",
            "statut",
            "cree_par",
            "cree_par_nom",
            "date_creation",
        ]

    def validate_lignes(self, lignes):
        if not lignes:
            raise serializers.ValidationError(
                "Une commande doit contenir au moins un médicament."
            )

        medicaments = [
            ligne["medicament"].id
            for ligne in lignes
        ]

        if len(medicaments) != len(set(medicaments)):
            raise serializers.ValidationError(
                "Un médicament ne peut apparaître qu'une seule fois dans une commande."
            )

        return lignes

    def create(self, validated_data):
        lignes_data = validated_data.pop("lignes")

        commande = Commande.objects.create(
            cree_par=self.context["request"].user,
            **validated_data,
        )

        for ligne_data in lignes_data:
            LigneCommande.objects.create(
                commande=commande,
                **ligne_data,
            )

        return commande