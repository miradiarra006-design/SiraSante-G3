from django.db import models
from django.contrib.auth.models import User
from django.utils import timezone


# ==========================================
# MODÈLE PATIENT
# ==========================================

class Patient(models.Model):

    numero_dossier = models.CharField(
        max_length=30,
        unique=True,
        editable=False
    )

    nom = models.CharField(max_length=100)

    prenom = models.CharField(max_length=100)

    date_naissance = models.DateField(
        null=True,
        blank=True
    )

    age = models.PositiveIntegerField(
        null=True,
        blank=True
    )

    sexe = models.CharField(
        max_length=10,
        choices=[
            ('M', 'Masculin'),
            ('F', 'Féminin'),
        ]
    )

    telephone = models.CharField(max_length=20)

    quartier = models.CharField(max_length=100)

    autre_contact = models.CharField(
        max_length=20,
        blank=True
    )

    date_creation = models.DateTimeField(auto_now_add=True)

    def save(self, *args, **kwargs):
        if not self.pk and not self.numero_dossier:
            super().save(*args, **kwargs)

            annee = timezone.now().year

            dernier_patient = Patient.objects.filter(
                numero_dossier__startswith=f"BKD-{annee}-"
            ).order_by('-id').first()

            if dernier_patient:
                dernier_numero = int(
                    dernier_patient.numero_dossier.split('-')[-1]
                )
                nouveau_numero = dernier_numero + 1
            else:
                nouveau_numero = 1

            self.numero_dossier = f"BKD-{annee}-{nouveau_numero:05d}"

            super().save(update_fields=['numero_dossier'])
            return

        super().save(*args, **kwargs)

    def __str__(self):
        return f"{self.numero_dossier} - {self.nom} {self.prenom}"


# ==========================================
# MODÈLE VISITE
# ==========================================

class Visite(models.Model):

    patient = models.ForeignKey(
        Patient,
        on_delete=models.PROTECT,
        related_name='visites'
    )

    utilisateur = models.ForeignKey(
        User,
        on_delete=models.PROTECT,
        related_name='visites_enregistrees'
    )

    date_reelle = models.DateTimeField()

    service = models.CharField(max_length=100)

    urgence = models.BooleanField(default=False)

    statut = models.CharField(max_length=30)

    def __str__(self):
        return f"Visite de {self.patient.nom} {self.patient.prenom}"

# ==========================================
# MODÈLE CONSULTATION
# ==========================================

class Consultation(models.Model):

    visite = models.OneToOneField(
        Visite,
        on_delete=models.PROTECT,
        related_name='consultation'
    )

    utilisateur = models.ForeignKey(
        User,
        on_delete=models.PROTECT,
        related_name='consultations_realisees'
    )
    constantes = models.TextField(blank=True)
    motif = models.TextField()
    diagnostic = models.TextField(blank=True)

    statut = models.CharField(max_length=30)

    date_validation = models.DateTimeField(
        null=True,
        blank=True
    )

    def __str__(self):
        return f"Consultation - {self.visite.patient.nom} {self.visite.patient.prenom}"
# ==========================================
# MODÈLE PRESCRIPTION
# ==========================================

class Prescription(models.Model):

    consultation = models.ForeignKey(
        Consultation,
        on_delete=models.PROTECT,
        related_name='prescriptions'
    )

    date = models.DateTimeField()

    def __str__(self):
        return f"Prescription du {self.date}"
# ==========================================
# MODÈLE LIGNE PRESCRIPTION
# ==========================================

class LignePrescription(models.Model):

    prescription = models.ForeignKey(
        Prescription,
        on_delete=models.PROTECT,
        related_name='lignes'
    )

    quantite_prescrite = models.PositiveIntegerField()

    posologie = models.TextField()

    def __str__(self):
        return (
            f"Ligne de prescription : "
            f"{self.quantite_prescrite} unité(s)"
        )