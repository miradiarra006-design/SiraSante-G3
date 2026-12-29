from rest_framework import serializers
from patients.models import Patient, Prescription

from .models import (
    Medicament,
    Fournisseur,
    Commande,
    LigneCommande,
    ReceptionCommande,
    Delivrance,
    LigneDelivrance,
    LigneLotDelivrance,
    LotMedicament,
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


class LigneDelivranceSerializer(serializers.Serializer):
    medicament = serializers.PrimaryKeyRelatedField(
        queryset=Medicament.objects.filter(actif=True)
    )

    quantite = serializers.IntegerField(min_value=1)


class LotDelivranceSerializer(serializers.ModelSerializer):
    numero_lot = serializers.CharField(
        source="lot.numero_lot",
        read_only=True,
    )

    date_peremption = serializers.DateField(
        source="lot.date_peremption",
        read_only=True,
    )

    class Meta:
        model = LigneLotDelivrance
        fields = [
            "id",
            "lot",
            "numero_lot",
            "date_peremption",
            "quantite_prelevee",
        ]


class DetailLigneDelivranceSerializer(serializers.ModelSerializer):
    medicament_nom = serializers.CharField(
        source="medicament.nom",
        read_only=True,
    )

    lots = LotDelivranceSerializer(
        many=True,
        read_only=True,
    )

    class Meta:
        model = LigneDelivrance
        fields = [
            "id",
            "medicament",
            "medicament_nom",
            "quantite",
            "lots",
        ]


class DelivranceSerializer(serializers.ModelSerializer):
    patient = serializers.PrimaryKeyRelatedField(
        queryset=Patient.objects.all()
    )

    prescription = serializers.PrimaryKeyRelatedField(
        queryset=Prescription.objects.all(),
        required=False,
        allow_null=True,
    )

    lignes = LigneDelivranceSerializer(
        many=True,
        write_only=True,
    )

    lignes_detail = DetailLigneDelivranceSerializer(
        source="lignes",
        many=True,
        read_only=True,
    )

    patient_nom = serializers.CharField(
        source="patient.nom",
        read_only=True,
    )

    patient_prenom = serializers.CharField(
        source="patient.prenom",
        read_only=True,
    )

    numero_dossier = serializers.CharField(
        source="patient.numero_dossier",
        read_only=True,
    )

    delivre_par_nom = serializers.CharField(
        source="delivre_par.username",
        read_only=True,
    )

    class Meta:
        model = Delivrance
        fields = [
            "id",
            "numero",
            "patient",
            "patient_nom",
            "patient_prenom",
            "numero_dossier",
            "prescription",
            "date_delivrance",
            "delivre_par",
            "delivre_par_nom",
            "observation",
            "lignes",
            "lignes_detail",
        ]

        read_only_fields = [
            "id",
            "numero",
            "date_delivrance",
            "delivre_par",
            "delivre_par_nom",
        ]

    def validate_lignes(self, lignes):
        if not lignes:
            raise serializers.ValidationError(
                "La délivrance doit contenir au moins un médicament."
            )

        medicaments = [
            ligne["medicament"].pk
            for ligne in lignes
        ]

        if len(medicaments) != len(set(medicaments)):
            raise serializers.ValidationError(
                "Un médicament ne peut apparaître qu'une seule fois."
            )

        return lignes

    def validate(self, attrs):
        patient = attrs.get("patient")
        prescription = attrs.get("prescription")

        if prescription and patient:
            if prescription.consultation.visite.patient_id != patient.pk:
                raise serializers.ValidationError({
                    "prescription": (
                        "Cette prescription ne correspond pas au patient."
                    )
                })

        return attrs

    def create(self, validated_data):
        from .services import enregistrer_delivrance

        lignes_data = validated_data.pop("lignes")
        patient = validated_data.pop("patient")
        prescription = validated_data.pop("prescription", None)

        request = self.context["request"]

        return enregistrer_delivrance(
            patient_id=patient.pk,
            prescription_id=prescription.pk if prescription else None,
            lignes_data=lignes_data,
            utilisateur=request.user,
            observation=validated_data.get("observation", ""),
            adresse_ip=request.META.get("REMOTE_ADDR"),
        )
