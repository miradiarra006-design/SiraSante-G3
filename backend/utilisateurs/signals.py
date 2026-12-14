from django.db.models.signals import post_migrate
from django.dispatch import receiver

from .roles import creer_roles


@receiver(post_migrate)
def creer_roles_sirasante(sender, **kwargs):
    """
    Crée les groupes de rôles manquants après chaque migration.

    La liste des rôles est définie une seule fois dans roles.py.
    """

    if sender.name == 'utilisateurs':
        creer_roles()
