from rest_framework.permissions import BasePermission


class PeutConsulterDossierMedical(BasePermission):
    """
    Autorise uniquement les médecins et les sages-femmes
    à consulter les dossiers médicaux.
    """

    message = (
        "Vous n'avez pas l'autorisation "
        "de consulter les dossiers médicaux."
    )

    def has_permission(self, request, view):

        utilisateur = request.user

        if not utilisateur or not utilisateur.is_authenticated:
            return False

        roles_autorises = [
            "Médecin",
            "Sage-femme",
        ]

        return utilisateur.groups.filter(
            name__in=roles_autorises
        ).exists()