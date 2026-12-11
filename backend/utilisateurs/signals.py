from django.db.models.signals import post_migrate
from django.dispatch import receiver
from django.contrib.auth.models import Group


@receiver(post_migrate)
def creer_roles_sirasante(sender, **kwargs):
    if sender.name == 'utilisateurs':
        roles = [
            'Administrateur',
            'Médecin',
            'Sage-femme',
            'Responsable',
            "Agent d'accueil",
            'Caissier',
            'Pharmacien',
            'Agent suivi CPN'
        ]

        for nom_role in roles:
            Group.objects.get_or_create(name=nom_role)