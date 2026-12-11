from django.db import models
from django.contrib.auth.models import User
class ProfilUtilisateur(models.Model):
    utilisateur = models.OneToOneField(User, on_delete=models.CASCADE, related_name='profil_utilisateur')
    telephone = models.CharField(max_length=20, blank=True)
    def __str__(self):
        return f"{self.utilisateur.first_name} - {self.utilisateur.last_name} "