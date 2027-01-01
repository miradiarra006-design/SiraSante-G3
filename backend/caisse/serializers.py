from django.conf import settings
from rest_framework import serializers

from .models import (
    Paiement,
    Tarif,
    Ticket,
    SessionCaisse,
    MouvementCaisse,
    HistoriqueModification,
    RapportFinancier


)

from .tarifs import age_en_annees, categorie_pour


class TarifSerializer(serializers.ModelSerializer):

    class Meta:
        model = Tarif
        fields = ["id", "categorie", "libelle", "montant"]


class PaiementSerializer(serializers.ModelSerializer):

    class Meta:
        model = Paiement

        fields = [
            "id",
            "montant",
            "mode",
            "reference_transaction",
            "date_paiement",
            "recu_par"
        ]

        read_only_fields = [
            "id",
            "date_paiement",
            "recu_par"
        ]

    def validate(self, data):

        ticket = self.context["ticket"]

        mode = data.get("mode", Paiement.Mode.ESPECES)

        reference = (
            data.get("reference_transaction") or ""
        ).strip().upper()

        if ticket.statut not in (
            Ticket.Statut.EN_ATTENTE,
            Ticket.Statut.DIFFERE
        ):
            raise serializers.ValidationError(
                "Ce ticket n'attend plus de paiement."
            )

        if data["montant"] != ticket.montant_applique:
            raise serializers.ValidationError({
                "montant": (
                    f"Le montant du ticket est de "
                    f"{ticket.montant_applique} FCFA."
                )
            })

        if mode == Paiement.Mode.MOBILE_MONEY:

            if not getattr(
                settings,
                "SIRASANTE_MOBILE_MONEY_ACTIF",
                False
            ):
                raise serializers.ValidationError({
                    "mode": (
                        "Paiement en espèces uniquement "
                        "(décision du client)."
                    )
                })

            if not reference:
                raise serializers.ValidationError({
                    "reference_transaction": (
                        "Référence de transaction obligatoire."
                    )
                })

            if Paiement.objects.filter(
                reference_transaction=reference
            ).exists():
                raise serializers.ValidationError({
                    "reference_transaction": (
                        "Référence déjà utilisée (RG08)."
                    )
                })

        elif reference:

            raise serializers.ValidationError({
                "reference_transaction": (
                    "Pas de référence pour un paiement en espèces."
                )
            })

        data["reference_transaction"] = reference or None

        return data


class TicketSerializer(serializers.ModelSerializer):

    service = serializers.ChoiceField(
        choices=[
            "CONSULTATION",
            "CPN",
            "VACCINATION"
        ],
        write_only=True
    )

    tarif_libelle = serializers.CharField(
        source="tarif.libelle",
        read_only=True
    )

    patient_nom = serializers.SerializerMethodField()

    patient_telephone = serializers.CharField(
        source="patient.telephone",
        read_only=True
    )

    paiements = PaiementSerializer(
        many=True,
        read_only=True
    )

    class Meta:

        model = Ticket

        fields = [
            "id",
            "uuid",
            "numero",
            "patient",
            "patient_nom",
            "patient_telephone",
            "service",
            "tarif_libelle",
            "montant_applique",
            "statut",
            "urgence",
            "date_creation",
            "paiements"
        ]

        read_only_fields = [
            "id",
            "numero",
            "montant_applique",
            "statut",
            "date_creation"
        ]

        extra_kwargs = {
            "uuid": {"required": False}
        }

    def get_patient_nom(self, obj):

        return f"{obj.patient.prenom} {obj.patient.nom}"

    def create(self, validated_data):

        service = validated_data.pop("service")

        urgence = validated_data.pop("urgence", False)

        categorie = categorie_pour(
            service,
            age_en_annees(validated_data["patient"])
        )

        tarif = Tarif.objects.get(
            categorie=categorie,
            actif=True
        )

        if urgence:

            statut = Ticket.Statut.DIFFERE

        else:

            statut = (
                Ticket.Statut.PAYE
                if tarif.montant == 0
                else Ticket.Statut.EN_ATTENTE
            )

        return Ticket.objects.create(
            tarif=tarif,
            montant_applique=tarif.montant,
            statut=statut,
            urgence=urgence,
            cree_par=self.context["request"].user,
            **validated_data
        )


class SessionCaisseSerializer(serializers.ModelSerializer):
    """US15 : ouverture et consultation de la caisse."""

    class Meta:

        model = SessionCaisse

        fields = [
            "id",
            "dateOuverture",
            "dateCloture",
            "soldeInitial",
            "totalEntrees",
            "totalSorties",
            "soldeFinalTheorique",
            "soldeFinalReel",
            "ecart",
            "motifEcart",
            "statut"
        ]

        read_only_fields = [
            "id",
            "dateOuverture",
            "dateCloture",
            "totalEntrees",
            "totalSorties",
            "soldeFinalTheorique",
            "soldeFinalReel",
            "ecart",
            "motifEcart",
            "statut"
        ]

    def validate_soldeInitial(self, value):

        if value < 0:
            raise serializers.ValidationError(
                "Le solde initial ne peut pas être négatif."
            )

        return value


class MouvementCaisseSerializer(serializers.ModelSerializer):
    """US16 : consultation des mouvements de caisse."""

    effectuePar_nom = serializers.CharField(
        source="effectuePar.username",
        read_only=True
    )

    class Meta:

        model = MouvementCaisse

        fields = [
            "id",
            "session",
            "type",
            "montant",
            "motif",
            "dateOperation",
            "effectuePar",
            "effectuePar_nom",
            "paiement"
        ]

        read_only_fields = [
            "id",
            "session",
            "dateOperation",
            "effectuePar",
            "effectuePar_nom",
            "paiement"
        ]


class MouvementOperationSerializer(serializers.Serializer):
    """Validation d'une entrée ou d'une sortie manuelle."""

    montant = serializers.IntegerField(min_value=1)

    motif = serializers.CharField(
        max_length=255,
        allow_blank=False,
        trim_whitespace=True
    )


class ClotureCaisseSerializer(serializers.Serializer):
    """Validation des informations de clôture."""

    soldeFinalReel = serializers.IntegerField(min_value=0)

    motifEcart = serializers.CharField(
        max_length=255,
        required=False,
        allow_blank=True
    )
class TicketModificationSerializer(serializers.Serializer):
    """US17 : validation de la modification d'un ticket."""

    service = serializers.ChoiceField(
        choices=[
            "CONSULTATION",
            "CPN",
            "VACCINATION"
        ],
        required=False
    )

    justification = serializers.CharField(
        max_length=500,
        allow_blank=False,
        trim_whitespace=True
    )


class MouvementModificationSerializer(serializers.Serializer):
    """US17 : validation de la modification d'une opération."""

    montant = serializers.IntegerField(
        min_value=1,
        required=False
    )

    motif = serializers.CharField(
        max_length=255,
        required=False,
        allow_blank=False,
        trim_whitespace=True
    )

    justification = serializers.CharField(
        max_length=500,
        allow_blank=False,
        trim_whitespace=True
    )    

class RapportFinancierSerializer(serializers.ModelSerializer):
    """US18 : sérialisation des rapports financiers."""

    class Meta:
        model = RapportFinancier

        fields = [
            "id",
            "mois",
            "annee",
            "type",
            "dateGeneration"
        ]

        read_only_fields = [
            "id",
            "dateGeneration"
        ]

    def validate_mois(self, value):
        if value is None:
            return value

        if value < 1 or value > 12:
            raise serializers.ValidationError(
                "Le mois doit être compris entre 1 et 12."
            )

        return value

    def validate_annee(self, value):
        if value < 2000 or value > 2100:
            raise serializers.ValidationError(
                "L'année doit être comprise entre 2000 et 2100."
            )

        return value