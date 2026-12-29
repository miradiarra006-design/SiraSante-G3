from django.conf import settings
from django.db import models
from django.utils import timezone


class Medicament(models.Model):
    """Catalogue des médicaments du CSCOM."""

    class Forme(models.TextChoices):
        COMPRIME = "COMPRIME", "Comprimé"
        GELULE = "GELULE", "Gélule"
        SIROP = "SIROP", "Sirop"
        INJECTABLE = "INJECTABLE", "Injectable"
        POMMADE = "POMMADE", "Pommade"
        AUTRE = "AUTRE", "Autre"

    code = models.CharField(max_length=30, unique=True)
    nom = models.CharField(max_length=150)
    dosage = models.CharField(max_length=100, blank=True)
    forme = models.CharField(
        max_length=20,
        choices=Forme.choices,
        default=Forme.AUTRE,
    )
    unite = models.CharField(max_length=50)
    actif = models.BooleanField(default=True)
    date_creation = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f"{self.nom} {self.dosage}".strip()


class Fournisseur(models.Model):
    """Fournisseur enregistré dans SiraSanté."""

    nom = models.CharField(max_length=150, unique=True)
    telephone = models.CharField(max_length=30)
    adresse = models.TextField()
    email = models.EmailField(blank=True)
    personne_contact = models.CharField(max_length=150, blank=True)
    actif = models.BooleanField(default=True)
    date_creation = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.nom


class Commande(models.Model):
    """Commande de médicaments auprès d'un fournisseur."""

    class Statut(models.TextChoices):
        BROUILLON = "BROUILLON", "Brouillon"
        ENVOYEE = "ENVOYEE", "Envoyée"
        PARTIELLEMENT_RECUE = "PARTIELLEMENT_RECUE", "Partiellement reçue"
        RECUE = "RECUE", "Entièrement reçue"
        ANNULEE = "ANNULEE", "Annulée"

    numero = models.CharField(max_length=30, unique=True, null=True, blank=True)
    fournisseur = models.ForeignKey(
        Fournisseur,
        on_delete=models.PROTECT,
        related_name="commandes",
    )
    date_commande = models.DateField(default=timezone.localdate)
    statut = models.CharField(
        max_length=25,
        choices=Statut.choices,
        default=Statut.BROUILLON,
    )
    cree_par = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="commandes_pharmacie_creees",
    )
    date_creation = models.DateTimeField(auto_now_add=True)

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)

        if not self.numero:
            self.numero = f"CMD-{timezone.localdate():%Y%m%d}-{self.pk:05d}"
            super().save(update_fields=["numero"])

    def __str__(self):
        return self.numero or f"Commande {self.pk}"


class LigneCommande(models.Model):
    """Médicament et quantité figurant dans une commande."""

    commande = models.ForeignKey(
        Commande,
        on_delete=models.CASCADE,
        related_name="lignes",
    )
    medicament = models.ForeignKey(
        Medicament,
        on_delete=models.PROTECT,
        related_name="lignes_commande",
    )
    quantite = models.PositiveIntegerField()
    prix_unitaire = models.PositiveIntegerField(default=0)

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["commande", "medicament"],
                name="unique_medicament_par_commande",
            ),
            models.CheckConstraint(
                condition=models.Q(quantite__gt=0),
                name="quantite_commande_positive",
            ),
        ]

    def __str__(self):
        return f"{self.medicament} - {self.quantite}"
class StockMedicament(models.Model):
    """Stock actuel disponible pour chaque médicament."""

    medicament = models.OneToOneField(
        Medicament,
        on_delete=models.PROTECT,
        related_name="stock",
    )
    quantite = models.PositiveIntegerField(default=0)
    date_modification = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.medicament.nom} : {self.quantite}"


class ReceptionCommande(models.Model):
    """Enregistrement d'une réception de commande."""

    commande = models.ForeignKey(
        Commande,
        on_delete=models.PROTECT,
        related_name="receptions",
    )
    numero = models.CharField(max_length=40, unique=True, blank=True)
    date_reception = models.DateTimeField(default=timezone.now)
    receptionnee_par = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="receptions_pharmacie",
    )
    observation = models.TextField(blank=True)

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)

        if not self.numero:
            self.numero = f"REC-{timezone.localdate():%Y%m%d}-{self.pk:05d}"
            super().save(update_fields=["numero"])

    def __str__(self):
        return self.numero or f"Réception {self.pk}"


class LigneReception(models.Model):
    """Quantité reçue pour un médicament d'une commande."""

    reception = models.ForeignKey(
        ReceptionCommande,
        on_delete=models.CASCADE,
        related_name="lignes",
    )
    ligne_commande = models.ForeignKey(
        LigneCommande,
        on_delete=models.PROTECT,
        related_name="lignes_reception",
    )
    quantite_recue = models.PositiveIntegerField()

    class Meta:
        constraints = [
            models.CheckConstraint(
                condition=models.Q(quantite_recue__gt=0),
                name="quantite_recue_positive",
            ),
        ]

    def __str__(self):
        return (
            f"{self.ligne_commande.medicament.nom} "
            f"- {self.quantite_recue}"
        )


class LotMedicament(models.Model):
    """Lot d'un médicament avec suivi de péremption et de quantité."""

    medicament = models.ForeignKey(
        Medicament,
        on_delete=models.PROTECT,
        related_name="lots",
    )
    numero_lot = models.CharField(max_length=100)
    date_peremption = models.DateField()
    quantite_initiale = models.PositiveIntegerField(default=0)
    quantite_restante = models.PositiveIntegerField(default=0)
    date_creation = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["medicament", "numero_lot"],
                name="unique_numero_lot_par_medicament",
            ),
            models.CheckConstraint(
                condition=models.Q(quantite_initiale__gte=0),
                name="lot_quantite_initiale_positive_ou_nulle",
            ),
            models.CheckConstraint(
                condition=models.Q(quantite_restante__gte=0),
                name="lot_quantite_restante_positive_ou_nulle",
            ),
            models.CheckConstraint(
                condition=models.Q(
                    quantite_restante__lte=models.F("quantite_initiale")
                ),
                name="lot_quantite_restante_inferieure_initiale",
            ),
        ]
        ordering = ["date_peremption", "id"]

    def __str__(self):
        return f"{self.medicament.nom} - {self.numero_lot}" 

class LigneLotReception(models.Model):
    """Quantité d'un lot apportée par une réception."""

    ligne_reception = models.ForeignKey(
        LigneReception,
        on_delete=models.PROTECT,
        related_name="lots",
    )
    lot = models.ForeignKey(
        LotMedicament,
        on_delete=models.PROTECT,
        related_name="historique_receptions",
    )
    quantite_recue = models.PositiveIntegerField()

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["ligne_reception", "lot"],
                name="unique_lot_par_ligne_reception",
            ),
            models.CheckConstraint(
                condition=models.Q(quantite_recue__gt=0),
                name="quantite_lot_recue_positive",
            ),
        ]

    def __str__(self):
        return f"{self.lot} - {self.quantite_recue}"

# ==========================================
# DELIVRANCES DE MEDICAMENTS
# US11
# ==========================================

class Delivrance(models.Model):
    """Enregistrement d'une délivrance de médicaments à un patient."""

    numero = models.CharField(
        max_length=40,
        unique=True,
        blank=True,
    )

    patient = models.ForeignKey(
        "patients.Patient",
        on_delete=models.PROTECT,
        related_name="delivrances",
    )

    prescription = models.ForeignKey(
        "patients.Prescription",
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="delivrances",
    )

    date_delivrance = models.DateTimeField(
        default=timezone.now,
    )

    delivre_par = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="delivrances_pharmacie",
    )

    observation = models.TextField(blank=True)

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)

        if not self.numero:
            self.numero = (
                f"DEL-{timezone.localdate():%Y%m%d}-{self.pk:05d}"
            )
            super().save(update_fields=["numero"])

    def __str__(self):
        return self.numero or f"Délivrance {self.pk}"


class LigneDelivrance(models.Model):
    """Médicament et quantité délivrés au patient."""

    delivrance = models.ForeignKey(
        Delivrance,
        on_delete=models.CASCADE,
        related_name="lignes",
    )

    medicament = models.ForeignKey(
        Medicament,
        on_delete=models.PROTECT,
        related_name="lignes_delivrance",
    )

    quantite = models.PositiveIntegerField()

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["delivrance", "medicament"],
                name="unique_medicament_par_delivrance",
            ),
            models.CheckConstraint(
                condition=models.Q(quantite__gt=0),
                name="quantite_delivrance_positive",
            ),
        ]

    def __str__(self):
        return f"{self.medicament.nom} - {self.quantite}"


class LigneLotDelivrance(models.Model):
    """Traçabilité des lots utilisés pour une délivrance."""

    ligne_delivrance = models.ForeignKey(
        LigneDelivrance,
        on_delete=models.PROTECT,
        related_name="lots",
    )

    lot = models.ForeignKey(
        LotMedicament,
        on_delete=models.PROTECT,
        related_name="historique_delivrances",
    )

    quantite_prelevee = models.PositiveIntegerField()

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["ligne_delivrance", "lot"],
                name="unique_lot_par_ligne_delivrance",
            ),
            models.CheckConstraint(
                condition=models.Q(quantite_prelevee__gt=0),
                name="quantite_lot_delivree_positive",
            ),
        ]

    def __str__(self):
        return f"{self.lot} - {self.quantite_prelevee}"