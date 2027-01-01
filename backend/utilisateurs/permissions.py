from rest_framework.permissions import BasePermission

from .roles import (
    ACTION_CREER_TICKET,
    ACTION_ENCAISSER,
    ACTION_ENREGISTRER_CONSULTATION,
    ACTION_VERIFIER_ASSURANCE,
    ACTION_VOIR_CONFLITS,
    ACTION_CONSULTER_DOSSIER,
    ACTION_ENREGISTRER_PATIENT,
    ACTION_GERER_UTILISATEURS,
    ACTION_RECHERCHER_PATIENT,
    ROLE_MEDECIN,
    a_la_permission,
    a_le_module,
    ROLE_CAISSIER,
    ROLE_AGENT_ACCUEIL,
)


class PermissionAction(BasePermission):
    """
    Permission générique basée sur une action métier déclarée dans
    utilisateurs/roles.py.

    Toute la logique de rôles vit dans roles.py : les vues ne font que
    déclarer l'action qu'elles protègent.
    """

    action = None
    message = "Vous n'avez pas l'autorisation d'effectuer cette action."

    def has_permission(self, request, view):
        return a_la_permission(request.user, self.action)


class PeutRechercherPatient(PermissionAction):
    """Tous les rôles peuvent rechercher un patient."""

    action = ACTION_RECHERCHER_PATIENT
    message = "Vous n'avez pas l'autorisation de rechercher un patient."


class PeutEnregistrerPatient(PermissionAction):
    """Seuls l'administrateur et l'agent d'accueil créent des patients."""

    action = ACTION_ENREGISTRER_PATIENT
    message = "Seul un agent d'accueil peut enregistrer un patient."

class PeutConsulterListePatients(PermissionAction):
    """Les rôles autorisés au module Patients peuvent consulter la liste."""

    action = ACTION_RECHERCHER_PATIENT
    message = "Vous n'avez pas l'autorisation de consulter la liste des patients."

class PeutConsulterTickets(BasePermission):
    """Autorise la consultation des tickets aux rôles concernés."""

    message = "Vous n'avez pas l'autorisation de consulter les tickets."

    def has_permission(self, request, view):
        return (
            request.user.is_authenticated
            and (
                request.user.groups.filter(
                    name__in=[
                        ROLE_MEDECIN,
                        ROLE_CAISSIER,
                        ROLE_AGENT_ACCUEIL,
                    ]
                ).exists()
                or request.user.is_superuser
            )
        )


class PeutConsulterDossierMedical(PermissionAction):
    """
    Autorise uniquement les médecins, sages-femmes, infirmiers
    (et l'administrateur) à consulter les dossiers médicaux.
    """

    action = ACTION_CONSULTER_DOSSIER
    message = (
        "Vous n'avez pas l'autorisation "
        "de consulter les dossiers médicaux."
    )


class PeutGererUtilisateurs(PermissionAction):
    """Seul l'administrateur gère les comptes et les rôles."""

    action = ACTION_GERER_UTILISATEURS
    message = "Seul l'administrateur peut gérer les comptes."


class PeutCreerTicket(PermissionAction):
    """US12 : agent d'accueil, caissier et administrateur créent les tickets."""

    action = ACTION_CREER_TICKET
    message = "Votre rôle ne permet pas de créer un ticket."


class PeutEncaisser(PermissionAction):
    """US13 : seuls le caissier et l'administrateur enregistrent un paiement."""

    action = ACTION_ENCAISSER
    message = "Seul le caissier peut encaisser un ticket."


class PeutVerifierAssurance(PermissionAction):
    """US05 : accueil, caissier et administrateur vérifient l'assurance."""

    action = ACTION_VERIFIER_ASSURANCE
    message = "Votre rôle ne permet pas de vérifier une assurance."


class PeutEnregistrerConsultation(PermissionAction):
    """US06 : médecins, sages-femmes, infirmiers (et administrateur) saisissent les consultations."""

    action = ACTION_ENREGISTRER_CONSULTATION
    message = "Votre rôle ne permet pas d'enregistrer une consultation."


class PeutVoirConflits(PermissionAction):
    """RG12 : l'administrateur, le responsable et les médecins consultent les conflits."""

    action = ACTION_VOIR_CONFLITS
    message = "Votre rôle ne permet pas de consulter les conflits de synchronisation."


def permission_module(module):
    """
    Fabrique une permission pour un module du menu (caisse, pharmacie,
    rapports, ...). Utile pour les futures vues de ces modules.
    """

    class _PermissionModule(BasePermission):
        message = (
            "Ce module n'est pas autorisé pour votre rôle."
        )

        def has_permission(self, request, view):
            return a_le_module(request.user, module)

    return _PermissionModule


class PeutDeclarerUrgence(BasePermission):
    """US14 : seul le médecin peut déclarer un soin d'urgence."""

    message = "Seul le médecin peut enregistrer un soin d'urgence."

    def has_permission(self, request, view):
        return (
            request.user.is_authenticated
            and request.user.groups.filter(name=ROLE_MEDECIN).exists()
        )
