import uuid

from django.conf import settings
from django.db import models
from django.db.models import Q
from django.utils import timezone


class Tarif(models.Model):
    """RG04 : tarifs du centre, en FCFA."""

    class Categorie(models.TextChoices):
        CONSULTATION_ADULTE = "CONSULTATION_ADULTE", "Consultation adulte"
        CONSULTATION_ENFANT = "CONSULTATION_ENFANT", "Consultation enfant de moins de 5 ans"
        CPN = "CPN", "Consultation prénatale"
        VACCINATION = "VACCINATION", "Vaccination"

    categorie = models.CharField(
        max_length=30,
        choices=Categorie.choices,
        unique=True
    )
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

    patient = models.ForeignKey(
        "patients.Patient",
        on_delete=models.PROTECT,
        related_name="tickets"
    )

    tarif = models.ForeignKey(Tarif, on_delete=models.PROTECT)

    montant_applique = models.PositiveIntegerField()

    statut = models.CharField(
        max_length=12,
        choices=Statut.choices,
        default=Statut.EN_ATTENTE
    )

    urgence = models.BooleanField(default=False)

    date_creation = models.DateTimeField(default=timezone.now)

    cree_par = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        on_delete=models.SET_NULL,
        related_name="tickets_crees"
    )

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)

        if not self.numero:
            self.numero = (
                f"T-{timezone.localdate():%Y%m%d}-{self.pk:05d}"
            )
            super().save(update_fields=["numero"])

    def __str__(self):
        return self.numero or f"Ticket {self.pk}"


class Paiement(models.Model):
    """US13 : paiement d'un ticket."""

    class Mode(models.TextChoices):
        ESPECES = "ESPECES", "Espèces"
        MOBILE_MONEY = "MOBILE_MONEY", "Mobile money"

    ticket = models.ForeignKey(
        Ticket,
        on_delete=models.PROTECT,
        related_name="paiements"
    )

    montant = models.PositiveIntegerField()

    mode = models.CharField(
        max_length=15,
        choices=Mode.choices,
        default=Mode.ESPECES
    )

    reference_transaction = models.CharField(
        max_length=60,
        unique=True,
        null=True,
        blank=True
    )

    date_paiement = models.DateTimeField(default=timezone.now)

    recu_par = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        on_delete=models.SET_NULL,
        related_name="paiements_recus"
    )

    def __str__(self):
        return f"{self.montant} FCFA - {self.ticket}"


class SessionCaisse(models.Model):
    """US15 et US16 : gestion complète d'une session de caisse."""

    class Statut(models.TextChoices):
        OUVERTE = "OUVERTE", "Ouverte"
        FERMEE = "FERMEE", "Fermée"

    dateOuverture = models.DateTimeField()

    dateCloture = models.DateTimeField(
        null=True,
        blank=True
    )

    soldeInitial = models.PositiveIntegerField()

    totalEntrees = models.PositiveIntegerField(default=0)

    totalSorties = models.PositiveIntegerField(default=0)

    soldeFinalTheorique = models.IntegerField(default=0)

    soldeFinalReel = models.PositiveIntegerField(
        null=True,
        blank=True
    )

    ecart = models.IntegerField(
        null=True,
        blank=True
    )

    motifEcart = models.CharField(
        max_length=255,
        blank=True,
        default=""
    )

    statut = models.CharField(
        max_length=10,
        choices=Statut.choices,
        default=Statut.OUVERTE
    )

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["statut"],
                condition=Q(statut="OUVERTE"),
                name="une_seule_session_caisse_ouverte"
            )
        ]

        ordering = ["-dateOuverture"]

    def __str__(self):
        return (
            f"Session caisse du {self.dateOuverture:%d/%m/%Y} "
            f"({self.statut})"
        )


class MouvementCaisse(models.Model):
    """US16 : enregistrement des entrées et sorties de caisse."""

    class Type(models.TextChoices):
        ENTREE = "ENTREE", "Entrée"
        SORTIE = "SORTIE", "Sortie"

    session = models.ForeignKey(
        SessionCaisse,
        on_delete=models.PROTECT,
        related_name="mouvements"
    )

    type = models.CharField(
        max_length=10,
        choices=Type.choices
    )

    montant = models.PositiveIntegerField()

    motif = models.CharField(max_length=255)

    dateOperation = models.DateTimeField(default=timezone.now)

    effectuePar = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        on_delete=models.SET_NULL,
        related_name="mouvements_caisse"
    )

    paiement = models.OneToOneField(
        Paiement,
        null=True,
        blank=True,
        on_delete=models.PROTECT,
        related_name="mouvement_caisse"
    )

    class Meta:
        ordering = ["-dateOperation"]

    def __str__(self):
        return (
            f"{self.get_type_display()} de {self.montant} FCFA "
            f"({self.session_id})"
        )
class HistoriqueModification(models.Model):
    """US17 : conserve la trace des modifications de tickets et de mouvements."""

    class TypeElement(models.TextChoices):
        TICKET = "TICKET", "Ticket"
        MOUVEMENT = "MOUVEMENT", "Mouvement de caisse"

    type_element = models.CharField(
        max_length=15,
        choices=TypeElement.choices
    )

    ticket = models.ForeignKey(
        Ticket,
        null=True,
        blank=True,
        on_delete=models.PROTECT,
        related_name="historique_modifications"
    )

    mouvement = models.ForeignKey(
        MouvementCaisse,
        null=True,
        blank=True,
        on_delete=models.PROTECT,
        related_name="historique_modifications"
    )

    anciennes_valeurs = models.JSONField()

    nouvelles_valeurs = models.JSONField()

    justification = models.TextField()

    effectuePar = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        on_delete=models.SET_NULL,
        related_name="modifications_caisse"
    )

    dateModification = models.DateTimeField(
        default=timezone.now
    )

    class Meta:
        ordering = ["-dateModification"]

    def __str__(self):
        return (
            f"Modification {self.type_element} "
            f"du {self.dateModification:%d/%m/%Y %H:%M}"
        )
class RapportFinancier(models.Model):
    """US18 : rapports financiers mensuels et annuels."""

    mois = models.PositiveSmallIntegerField(
        null=True,
        blank=True
    )

    annee = models.PositiveSmallIntegerField()

    type = models.CharField(
        max_length=50,
        default="FINANCIER_MENSUEL"
    )

    dateGeneration = models.DateTimeField(
        auto_now_add=True
    )

    class Meta:
        ordering = ["-annee", "-mois", "-dateGeneration"]

    def __str__(self):
        if self.mois is None:
            return f"Rapport financier annuel {self.annee}"

        return f"Rapport financier {self.mois:02d}/{self.annee}"