from django.conf import settings
from django.db import models
from django.utils import timezone


class AssurancePatient(models.Model):
    """US05 : informations d'assurance d'un patient, vérifiées à l'accueil."""

    class Statut(models.TextChoices):
        A_VERIFIER = "A_VERIFIER", "À vérifier"
        VALIDE = "VALIDE", "Valide"
        EXPIREE = "EXPIREE", "Expirée"
        INCOMPLETE = "INCOMPLETE", "Informations incomplètes"

    patient = models.ForeignKey("patients.Patient", on_delete=models.CASCADE, related_name="assurances")
    organisme = models.CharField(max_length=100)
    numero_assure = models.CharField(max_length=50, blank=True)
    date_validite = models.DateField(null=True, blank=True)
    statut = models.CharField(max_length=12, choices=Statut.choices, default=Statut.A_VERIFIER)
    verifie_par = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True,
                                    on_delete=models.SET_NULL, related_name="assurances_verifiees")
    date_verification = models.DateTimeField(null=True, blank=True)
    cree_le = models.DateTimeField(auto_now_add=True)

    def verifier(self, utilisateur=None):
        """Complète : organisme et numéro renseignés ; non expirée à la date du jour."""
        if not self.organisme or not self.numero_assure:
            self.statut = self.Statut.INCOMPLETE
        elif self.date_validite and self.date_validite < timezone.localdate():
            self.statut = self.Statut.EXPIREE
        else:
            self.statut = self.Statut.VALIDE
        self.verifie_par = utilisateur
        self.date_verification = timezone.now()
        self.save(update_fields=["statut", "verifie_par", "date_verification"])
        return self.statut

    def __str__(self):
        return f"{self.organisme} {self.numero_assure}"
