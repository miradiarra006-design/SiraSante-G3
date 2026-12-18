import uuid

from django.db import models
from django.utils import timezone


class SuiviConsultation(models.Model):
    """Complète patients.Consultation sans toucher à ce modèle : date prévue, ticket payé (RG03)
    et identifiant unique de la consultation."""

    consultation = models.OneToOneField("patients.Consultation", on_delete=models.CASCADE, related_name="suivi")
    uuid = models.UUIDField(default=uuid.uuid4, unique=True)
    # Date indicative du rendez-vous : un retard ne bloque pas le patient.
    date_prevue = models.DateField(null=True, blank=True)
    ticket = models.ForeignKey("caisse.Ticket", null=True, blank=True, on_delete=models.PROTECT,
                               related_name="consultations")
    modifie_le = models.DateTimeField(default=timezone.now)

    def __str__(self):
        return f"Suivi de la consultation {self.consultation_id}"
