from rest_framework import generics, permissions, status
from rest_framework.exceptions import PermissionDenied
from rest_framework.response import Response
from rest_framework.views import APIView

from django.contrib.auth.models import User

from audit.models import JournalAudit

from .permissions import PeutGererUtilisateurs
from .roles import construire_profil, est_administrateur
from .serializers import UtilisateurSerializer


class ProfilView(APIView):
    """
    Profil du compte connecté : rôle, tableau de bord et modules autorisés.

    Le frontend s'en sert pour afficher le bon tableau de bord. Il ne
    définit aucun droit : le backend revérifie chaque requête.
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        profil = construire_profil(request.user)

        if profil is None:
            return Response(
                {
                    "detail": (
                        "Aucun rôle n'est attribué à ce compte. "
                        "Contactez l'administrateur."
                    ),
                    "code": "sans_role",
                },
                status=status.HTTP_403_FORBIDDEN,
            )

        return Response(profil)


class GestionUtilisateursView(generics.ListCreateAPIView):

    serializer_class = UtilisateurSerializer

    permission_classes = [
        permissions.IsAuthenticated,
        PeutGererUtilisateurs,
    ]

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

    permission_classes = [
        permissions.IsAuthenticated,
        PeutGererUtilisateurs,
    ]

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
