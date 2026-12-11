from django.db import models
from django.contrib.auth.models import User


class JournalAudit(models.Model):

    utilisateur = models.ForeignKey(
        User,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='actions_audit'
    )

    action = models.CharField(max_length=100)

    description = models.TextField()

    date_action = models.DateTimeField(auto_now_add=True)

    adresse_ip = models.GenericIPAddressField(
        null=True,
        blank=True
    )

    def __str__(self):
        return f"{self.action} - {self.date_action}"