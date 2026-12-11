from rest_framework import generics, permissions
from rest_framework.exceptions import PermissionDenied
from django.contrib.auth.models import User
from audit.models import JournalAudit
from .serializers import UtilisateurSerializer


def est_administrateur(user):
    return (
        user.is_superuser
        or user.groups.filter(name='Administrateur').exists()
    )


class GestionUtilisateursView(generics.ListCreateAPIView):

    serializer_class = UtilisateurSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        if not est_administrateur(self.request.user):
            raise PermissionDenied(
                "Seul l'administrateur peut gérer les comptes."
            )

        return User.objects.all()

    def perform_create(self, serializer):
        if not est_administrateur(self.request.user):
            raise PermissionDenied(
                "Seul l'administrateur peut créer des comptes."
            )

        utilisateur = serializer.save()

        JournalAudit.objects.create(
            utilisateur=self.request.user,
            action="CREATION_COMPTE",
            description=(
                f"Création du compte {utilisateur.username} "
                "avec le rôle attribué."
            ),
            adresse_ip=self.request.META.get('REMOTE_ADDR')
        )


class ModificationUtilisateurView(generics.RetrieveUpdateAPIView):

    serializer_class = UtilisateurSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        if not est_administrateur(self.request.user):
            raise PermissionDenied(
                "Seul l'administrateur peut modifier les comptes."
            )

        return User.objects.all()

    def perform_update(self, serializer):
        ancien_etat = serializer.instance.is_active

        utilisateur = serializer.save()

        if ancien_etat != utilisateur.is_active:
            action = (
                "ACTIVATION_COMPTE"
                if utilisateur.is_active
                else "DESACTIVATION_COMPTE"
            )

            description = (
                f"Le compte {utilisateur.username} a été "
                f"{'activé' if utilisateur.is_active else 'désactivé'}."
            )
        else:
            action = "MODIFICATION_COMPTE"
            description = f"Modification du compte {utilisateur.username}."

        JournalAudit.objects.create(
            utilisateur=self.request.user,
            action=action,
            description=description,
            adresse_ip=self.request.META.get('REMOTE_ADDR')
        )