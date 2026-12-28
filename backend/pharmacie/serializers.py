from rest_framework import serializers

from .models import (
    Medicament,
    Fournisseur,
    Commande,
    LigneCommande,
    ReceptionCommande,
    LigneReception,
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
                "Une commande doit contenir au moins un mÃ©dicament."
            )

        medicaments = [
            ligne["medicament"].id
            for ligne in lignes
        ]

        if len(medicaments) != len(set(medicaments)):
            raise serializers.ValidationError(
                "Un mÃ©dicament ne peut apparaÃ®tre qu'une seule fois dans une commande."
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
class LigneReceptionSerializer(serializers.Serializer):
    ligne_commande = serializers.PrimaryKeyRelatedField(
        queryset=LigneCommande.objects.all()
    )
    quantite_recue = serializers.IntegerField(min_value=1)


class ReceptionCommandeSerializer(serializers.ModelSerializer):
    lignes = LigneReceptionSerializer(many=True)

    commande_numero = serializers.CharField(
        source="commande.numero",
        read_only=True,
    )

    receptionnee_par_nom = serializers.CharField(
        source="receptionnee_par.username",
        read_only=True,
    )

    class Meta:
        model = ReceptionCommande
        fields = [
            "id",
            "numero",
            "commande",
            "commande_numero",
            "date_reception",
            "receptionnee_par",
            "receptionnee_par_nom",
            "observation",
            "lignes",
        ]

        read_only_fields = [
            "id",
            "numero",
            "date_reception",
            "receptionnee_par",
            "receptionnee_par_nom",
        ]

    def validate_lignes(self, lignes):
        if not lignes:
            raise serializers.ValidationError(
                "La rÃ©ception doit contenir au moins un mÃ©dicament."
            )

        identifiants = [
            ligne["ligne_commande"].pk for ligne in lignes
        ]

        if len(identifiants) != len(set(identifiants)):
            raise serializers.ValidationError(
                "Une ligne de commande ne peut apparaÃ®tre qu'une seule fois."
            )

        return lignes

    def create(self, validated_data):
        from .services import enregistrer_reception

        lignes_data = validated_data.pop("lignes")
        commande = validated_data.pop("commande")

        request = self.context["request"]

        return enregistrer_reception(
            commande_id=commande.pk,
            lignes_data=lignes_data,
            utilisateur=request.user,
            observation=validated_data.get("observation", ""),
            adresse_ip=request.META.get("REMOTE_ADDR"),
        )
