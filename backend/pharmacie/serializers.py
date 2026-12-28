from rest_framework import serializers

from .models import (
    Medicament,
    Fournisseur,
    Commande,
    LigneCommande,
    ReceptionCommande,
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

        read_only_fields = ["id", "date_creation"]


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

        read_only_fields = ["id", "date_creation"]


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
                "Un médicament ne peut apparaître qu'une seule fois "
                "dans une commande."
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


# Données reçues pour chaque lot lors d'une réception.
class LotReceptionSerializer(serializers.Serializer):

    numero_lot = serializers.CharField(
        max_length=100,
        trim_whitespace=True,
    )

    date_peremption = serializers.DateField()

    quantite_recue = serializers.IntegerField(
        min_value=1,
    )


# Données d'une ligne de réception.
class LigneReceptionSerializer(serializers.Serializer):

    ligne_commande = serializers.PrimaryKeyRelatedField(
        queryset=LigneCommande.objects.all(),
        write_only=True,
    )

    lots = LotReceptionSerializer(
        many=True,
        allow_empty=False,
        write_only=True,
    )

    def to_representation(self, instance):
        """
        Affiche les informations d'une ligne de réception
        et les lots réellement enregistrés en base de données.
        """

        lots = instance.lots.select_related("lot").all()

        return {
            "id": instance.pk,
            "ligne_commande": instance.ligne_commande_id,
            "medicament_nom": instance.ligne_commande.medicament.nom,
            "quantite_recue": instance.quantite_recue,
            "lots": [
                {
                    "numero_lot": ligne_lot.lot.numero_lot,
                    "date_peremption": ligne_lot.lot.date_peremption,
                    "quantite_recue": ligne_lot.quantite_recue,
                }
                for ligne_lot in lots
            ],
        }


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
                "La réception doit contenir au moins un médicament."
            )

        identifiants = [
            ligne["ligne_commande"].pk
            for ligne in lignes
        ]

        if len(identifiants) != len(set(identifiants)):
            raise serializers.ValidationError(
                "Une ligne de commande ne peut apparaître "
                "qu'une seule fois."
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