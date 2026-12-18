from rest_framework import serializers

from .models import Tarif, Ticket
from .tarifs import age_en_annees, categorie_pour


class TarifSerializer(serializers.ModelSerializer):
    class Meta:
        model = Tarif
        fields = ["id", "categorie", "libelle", "montant"]


class TicketSerializer(serializers.ModelSerializer):
    service = serializers.ChoiceField(choices=["CONSULTATION", "CPN", "VACCINATION"], write_only=True)
    tarif_libelle = serializers.CharField(source="tarif.libelle", read_only=True)
    patient_nom = serializers.SerializerMethodField()
    patient_telephone = serializers.CharField(source="patient.telephone", read_only=True)

    class Meta:
        model = Ticket
        fields = ["id", "uuid", "numero", "patient", "patient_nom", "patient_telephone", "service",
                  "tarif_libelle", "montant_applique", "statut", "urgence", "date_creation"]
        read_only_fields = ["id", "numero", "montant_applique", "statut", "urgence", "date_creation"]
        extra_kwargs = {"uuid": {"required": False}}

    def get_patient_nom(self, obj):
        return f"{obj.patient.prenom} {obj.patient.nom}"

    def create(self, validated_data):
        service = validated_data.pop("service")
        categorie = categorie_pour(service, age_en_annees(validated_data["patient"]))
        tarif = Tarif.objects.get(categorie=categorie, actif=True)
        statut = Ticket.Statut.PAYE if tarif.montant == 0 else Ticket.Statut.EN_ATTENTE  # vaccination gratuite
        return Ticket.objects.create(tarif=tarif, montant_applique=tarif.montant, statut=statut,
                                     cree_par=self.context["request"].user, **validated_data)
