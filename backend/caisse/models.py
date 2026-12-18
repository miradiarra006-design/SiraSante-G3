import uuid

from django.conf import settings
from django.db import models
from django.utils import timezone


class Tarif(models.Model):
    """RG04 : tarifs du centre, en FCFA."""

    class Categorie(models.TextChoices):
        CONSULTATION_ADULTE = "CONSULTATION_ADULTE", "Consultation adulte"
        CONSULTATION_ENFANT = "CONSULTATION_ENFANT", "Consultation enfant de moins de 5 ans"
        CPN = "CPN", "Consultation prénatale"
        VACCINATION = "VACCINATION", "Vaccination"

    categorie = models.CharField(max_length=30, choices=Categorie.choices, unique=True)
    libelle = models.CharField(max_length=100)
    montant = models.PositiveIntegerField()
    actif = models.BooleanField(default=True)

    def __str__(self):
        return f"{self.libelle} ({self.montant} FCFA)"


class Ticket(models.Model):
    class Statut(models.TextChoices):
        EN_ATTENTE = "EN_ATTENTE", "En attente de paiement"
        PAYE = "PAYE", "Payé"
        DIFFERE = "DIFFERE", "Paiement différé (urgence)"
        ANNULE = "ANNULE", "Annulé"

    uuid = models.UUIDField(default=uuid.uuid4, unique=True)
    numero = models.CharField(max_length=30, unique=True, null=True, blank=True)
    patient = models.ForeignKey("patients.Patient", on_delete=models.PROTECT, related_name="tickets")
    tarif = models.ForeignKey(Tarif, on_delete=models.PROTECT)
    # Montant du tarif au moment de la création : il ne change pas si le tarif change ensuite.
    montant_applique = models.PositiveIntegerField()
    statut = models.CharField(max_length=12, choices=Statut.choices, default=Statut.EN_ATTENTE)
    urgence = models.BooleanField(default=False)
    date_creation = models.DateTimeField(default=timezone.now)
    cree_par = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, on_delete=models.SET_NULL, related_name="tickets_crees")

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)
        if not self.numero:
            self.numero = f"T-{timezone.localdate():%Y%m%d}-{self.pk:05d}"
            super().save(update_fields=["numero"])

    def __str__(self):
        return self.numero or f"Ticket {self.pk}"


class Paiement(models.Model):
    """US13 : paiement d'un ticket. Le client n'accepte que les espèces."""

    class Mode(models.TextChoices):
        ESPECES = "ESPECES", "Espèces"
        MOBILE_MONEY = "MOBILE_MONEY", "Mobile money"

    ticket = models.ForeignKey(Ticket, on_delete=models.PROTECT, related_name="paiements")
    montant = models.PositiveIntegerField()
    mode = models.CharField(max_length=15, choices=Mode.choices, default=Mode.ESPECES)
    # RG08 : unique dans le système. Vide (NULL) pour les espèces.
    reference_transaction = models.CharField(max_length=60, unique=True, null=True, blank=True)
    date_paiement = models.DateTimeField(default=timezone.now)
    recu_par = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, on_delete=models.SET_NULL, related_name="paiements_recus")

    def __str__(self):
        return f"{self.montant} FCFA - {self.ticket}"
