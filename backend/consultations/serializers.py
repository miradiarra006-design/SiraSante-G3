from datetime import timedelta

from django.conf import settings
from django.utils import timezone
from rest_framework import serializers

from caisse.models import Ticket
from patients.models import Patient
from .models import ConflitSync, SuiviConsultation


class ConsultationEntreeSerializer(serializers.Serializer):
    """Données saisies pour une consultation (création, ou modification partielle)."""

    uuid = serializers.UUIDField(required=False)
    patient = serializers.PrimaryKeyRelatedField(queryset=Patient.objects.all())
    ticket_numero = serializers.CharField(required=False, allow_blank=True)
    date_prevue = serializers.DateField(required=False, allow_null=True)
    date_reelle = serializers.DateTimeField(required=False)
    service = serializers.CharField(required=False, allow_blank=True, max_length=100)
    motif = serializers.CharField()
    constantes = serializers.CharField(required=False, allow_blank=True)
    diagnostic = serializers.CharField(required=False, allow_blank=True)
    modifie_le = serializers.DateTimeField(required=False)

    def validate_date_reelle(self, valeur):
        if valeur > timezone.now() + timedelta(minutes=5):
            raise serializers.ValidationError("La date réelle ne peut pas être dans le futur.")
        return valeur

    def validate(self, data):
        numero = (data.pop("ticket_numero", "") or "").strip()
        patient = data.get("patient")
        if numero:
            ticket = Ticket.objects.filter(numero=numero).first()
            if ticket is None:
                raise serializers.ValidationError({"ticket_numero": "Ticket introuvable."})
            if patient and ticket.patient_id != patient.pk:
                raise serializers.ValidationError({"ticket_numero": "Ce ticket appartient à un autre patient."})
            paye = ticket.statut == Ticket.Statut.PAYE
            urgence = ticket.urgence and ticket.statut == Ticket.Statut.DIFFERE
            if not (paye or urgence):
                raise serializers.ValidationError({"ticket_numero": "Ticket non payé : pas de consultation (RG03)."})
            deja = SuiviConsultation.objects.filter(ticket=ticket)
            if data.get("uuid"):
                deja = deja.exclude(uuid=data["uuid"])
            if deja.exists():
                raise serializers.ValidationError({"ticket_numero": "Ce ticket a déjà servi pour une consultation."})
            data["ticket"] = ticket
        elif not self.partial and getattr(settings, "SIRASANTE_EXIGER_TICKET", True):
            raise serializers.ValidationError({"ticket_numero": "Pas de consultation sans ticket payé (RG03)."})
        return data


class ConflitSerializer(serializers.ModelSerializer):
    class Meta:
        model = ConflitSync
        fields = ["id", "entite", "objet_uuid", "detail", "date_detection", "resolu"]
