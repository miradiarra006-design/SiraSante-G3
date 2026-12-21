"""
Source de vérité unique des rôles, des modules et des tableaux de bord
de SiraSanté.

Le frontend Flutter ne décide JAMAIS des droits : il lit cette matrice via
l'API /api/moi/ et le backend réapplique les mêmes règles à chaque requête.
"""

from django.contrib.auth.models import Group


# ==========================================
# RÔLES
# ==========================================

ROLE_ADMIN = "Administrateur"
ROLE_MEDECIN = "Médecin"
ROLE_SAGE_FEMME = "Sage-femme"
ROLE_RESPONSABLE = "Responsable"
ROLE_AGENT_ACCUEIL = "Agent d'accueil"
ROLE_CAISSIER = "Caissier"
ROLE_PHARMACIEN = "Pharmacien"
ROLE_AGENT_CPN = "Agent suivi CPN"
ROLE_INFIRMIER = "Infirmier"

# Ordre d'affichage dans l'administration.
ROLES = [
    ROLE_ADMIN,
    ROLE_MEDECIN,
    ROLE_SAGE_FEMME,
    ROLE_INFIRMIER,
    ROLE_AGENT_ACCUEIL,
    ROLE_CAISSIER,
    ROLE_PHARMACIEN,
    ROLE_AGENT_CPN,
    ROLE_RESPONSABLE,
]

# Priorité lorsqu'un compte possède plusieurs rôles : le premier gagne.
PRIORITE_ROLES = [
    ROLE_ADMIN,
    ROLE_RESPONSABLE,
    ROLE_MEDECIN,
    ROLE_SAGE_FEMME,
    ROLE_INFIRMIER,
    ROLE_PHARMACIEN,
    ROLE_CAISSIER,
    ROLE_AGENT_ACCUEIL,
    ROLE_AGENT_CPN,
]


# ==========================================
# MODULES DE L'APPLICATION
# ==========================================

MODULE_ACCUEIL = "accueil"
MODULE_PATIENTS = "patients"
MODULE_CONSULTATIONS = "consultations"
MODULE_MEDICAL = "medical"
MODULE_CAISSE = "caisse"
MODULE_PHARMACIE = "pharmacie"
MODULE_CPN = "cpn"
MODULE_RAPPORTS = "rapports"
MODULE_UTILISATEURS = "utilisateurs"
MODULE_PARAMETRES = "parametres"

# Ordre des entrées du menu latéral.
ORDRE_MODULES = [
    MODULE_ACCUEIL,
    MODULE_PATIENTS,
    MODULE_CONSULTATIONS,
    MODULE_MEDICAL,
    MODULE_CPN,
    MODULE_CAISSE,
    MODULE_PHARMACIE,
    MODULE_RAPPORTS,
    MODULE_UTILISATEURS,
    MODULE_PARAMETRES,
]

LIBELLES_MODULES = {
    MODULE_ACCUEIL: "Accueil",
    MODULE_PATIENTS: "Patients",
    MODULE_CONSULTATIONS: "Consultations",
    MODULE_MEDICAL: "Médical",
    MODULE_CPN: "Suivi CPN",
    MODULE_CAISSE: "Caisse",
    MODULE_PHARMACIE: "Pharmacie",
    MODULE_RAPPORTS: "Rapports",
    MODULE_UTILISATEURS: "Utilisateurs",
    MODULE_PARAMETRES: "Paramètres",
}


# ==========================================
# AUTORISATIONS PAR MODULE
# ==========================================

ROLES_PAR_MODULE = {
    MODULE_ACCUEIL: set(ROLES),

    # Tout le monde peut rechercher un patient.
    MODULE_PATIENTS: set(ROLES),

    MODULE_CONSULTATIONS: {
        ROLE_ADMIN,
        ROLE_MEDECIN,
        ROLE_SAGE_FEMME,
        ROLE_INFIRMIER,
    },

    MODULE_MEDICAL: {
        ROLE_ADMIN,
        ROLE_MEDECIN,
        ROLE_SAGE_FEMME,
        ROLE_INFIRMIER,
    },

    MODULE_CPN: {
        ROLE_ADMIN,
        ROLE_MEDECIN,
        ROLE_SAGE_FEMME,
        ROLE_AGENT_CPN,
    },

    MODULE_CAISSE: {
        ROLE_ADMIN,
        ROLE_CAISSIER,
    },

    MODULE_PHARMACIE: {
        ROLE_ADMIN,
        ROLE_PHARMACIEN,
    },

    MODULE_RAPPORTS: {
        ROLE_ADMIN,
        ROLE_RESPONSABLE,
        ROLE_MEDECIN,
        ROLE_SAGE_FEMME,
        ROLE_PHARMACIEN,
        ROLE_CAISSIER,
    },

    MODULE_UTILISATEURS: {
        ROLE_ADMIN,
    },

    MODULE_PARAMETRES: {
        ROLE_ADMIN,
    },
}


def modules_du_role(role):
    """Retourne les modules autorisés pour un rôle, dans l'ordre du menu."""

    return [
        module
        for module in ORDRE_MODULES
        if role in ROLES_PAR_MODULE.get(module, set())
    ]


MODULES_PAR_ROLE = {
    role: modules_du_role(role)
    for role in ROLES
}


# ==========================================
# TABLEAUX DE BORD PAR RÔLE
# ==========================================

TABLEAU_ADMINISTRATION = "administration"
TABLEAU_ACCUEIL = "accueil"
TABLEAU_CAISSE = "caisse"
TABLEAU_MEDICAL = "medical"
TABLEAU_PHARMACIE = "pharmacie"
TABLEAU_CPN = "cpn"
TABLEAU_SUPERVISION = "supervision"

TABLEAU_PAR_ROLE = {
    ROLE_ADMIN: TABLEAU_ADMINISTRATION,
    ROLE_AGENT_ACCUEIL: TABLEAU_ACCUEIL,
    ROLE_CAISSIER: TABLEAU_CAISSE,
    ROLE_MEDECIN: TABLEAU_MEDICAL,
    ROLE_SAGE_FEMME: TABLEAU_MEDICAL,
    ROLE_INFIRMIER: TABLEAU_MEDICAL,
    ROLE_PHARMACIEN: TABLEAU_PHARMACIE,
    ROLE_AGENT_CPN: TABLEAU_CPN,
    ROLE_RESPONSABLE: TABLEAU_SUPERVISION,
}

TITRES_TABLEAUX = {
    TABLEAU_ADMINISTRATION: "Tableau de bord Administration",
    TABLEAU_ACCUEIL: "Tableau de bord Accueil",
    TABLEAU_CAISSE: "Tableau de bord Caisse",
    TABLEAU_MEDICAL: "Tableau de bord Médical",
    TABLEAU_PHARMACIE: "Tableau de bord Pharmacie",
    TABLEAU_CPN: "Tableau de bord Suivi CPN",
    TABLEAU_SUPERVISION: "Tableau de bord Supervision",
}


# ==========================================
# ACTIONS MÉTIER (contrôle fin)
# ==========================================

ACTION_RECHERCHER_PATIENT = "patients.rechercher"
ACTION_ENREGISTRER_PATIENT = "patients.enregistrer"
ACTION_CONSULTER_DOSSIER = "patients.dossier"
ACTION_GERER_UTILISATEURS = "utilisateurs.gerer"
ACTION_CREER_TICKET = "caisse.creer_ticket"
ACTION_ENCAISSER = "caisse.encaisser"
ACTION_VERIFIER_ASSURANCE = "assurances.verifier"
ACTION_ENREGISTRER_CONSULTATION = "consultations.enregistrer"
ACTION_VOIR_CONFLITS = "synchronisation.conflits"

ACTIONS_PAR_ROLE = {
    ACTION_RECHERCHER_PATIENT: set(ROLES),
    ACTION_ENREGISTRER_PATIENT: {
        ROLE_ADMIN,
        ROLE_AGENT_ACCUEIL,
    },
    ACTION_CONSULTER_DOSSIER: {
        ROLE_ADMIN,
        ROLE_MEDECIN,
        ROLE_SAGE_FEMME,
        ROLE_INFIRMIER,
    },
    ACTION_GERER_UTILISATEURS: {
        ROLE_ADMIN,
    },

    # US12 : l'agent d'accueil délivre le ticket, le caissier peut aussi le créer.
    ACTION_CREER_TICKET: {
        ROLE_ADMIN,
        ROLE_AGENT_ACCUEIL,
        ROLE_CAISSIER,
    },

    # US13 : seul le caissier encaisse un ticket.
    ACTION_ENCAISSER: {
        ROLE_ADMIN,
        ROLE_CAISSIER,
    },

    # US05 : l'agent d'accueil vérifie l'assurance du patient.
    ACTION_VERIFIER_ASSURANCE: {
        ROLE_ADMIN,
        ROLE_AGENT_ACCUEIL,
        ROLE_CAISSIER,
    },

    # US06 : le personnel soignant enregistre les consultations.
    ACTION_ENREGISTRER_CONSULTATION: {
        ROLE_ADMIN,
        ROLE_MEDECIN,
        ROLE_SAGE_FEMME,
        ROLE_INFIRMIER,
    },

    # US07 / RG12 : conflits de synchronisation signalés au responsable médical.
    ACTION_VOIR_CONFLITS: {
        ROLE_ADMIN,
        ROLE_RESPONSABLE,
        ROLE_MEDECIN,
    },
}


# ==========================================
# FONCTIONS UTILITAIRES
# ==========================================

def est_authentifie(utilisateur):
    return bool(utilisateur) and getattr(
        utilisateur, "is_authenticated", False
    )


def est_superutilisateur(utilisateur):
    return bool(utilisateur) and getattr(
        utilisateur, "is_superuser", False
    )


def a_un_des_roles(utilisateur, roles):
    """Vrai si l'utilisateur possède au moins un des rôles fournis."""

    if not est_authentifie(utilisateur):
        return False

    if est_superutilisateur(utilisateur):
        return True

    if not roles:
        return False

    return utilisateur.groups.filter(
        name__in=list(roles)
    ).exists()


def est_administrateur(utilisateur):
    return a_un_des_roles(utilisateur, {ROLE_ADMIN})


def a_le_module(utilisateur, module):
    return a_un_des_roles(
        utilisateur,
        ROLES_PAR_MODULE.get(module, set()),
    )


def a_la_permission(utilisateur, action):
    return a_un_des_roles(
        utilisateur,
        ACTIONS_PAR_ROLE.get(action, set()),
    )


def roles_de(utilisateur):
    """Liste triée des rôles réels du compte."""

    if not est_authentifie(utilisateur):
        return []

    if est_superutilisateur(utilisateur):
        return [ROLE_ADMIN]

    noms = set(
        utilisateur.groups.values_list("name", flat=True)
    )

    return [role for role in PRIORITE_ROLES if role in noms]


def role_principal(utilisateur):
    roles = roles_de(utilisateur)

    return roles[0] if roles else None


def modules_de(utilisateur):
    """Union des modules de tous les rôles du compte."""

    modules = set()

    for role in roles_de(utilisateur):
        modules.update(MODULES_PAR_ROLE.get(role, []))

    return [
        module
        for module in ORDRE_MODULES
        if module in modules
    ]


def construire_profil(utilisateur):
    """
    Représentation du compte connecté envoyée au frontend.

    Retourne None si le compte n'a aucun rôle exploitable : il ne doit
    alors accéder à aucun tableau de bord.
    """

    role = role_principal(utilisateur)

    if role is None:
        return None

    tableau = TABLEAU_PAR_ROLE.get(role)

    if tableau is None:
        return None

    try:
        telephone = utilisateur.profil_utilisateur.telephone
    except Exception:
        telephone = ""

    return {
        "id": utilisateur.id,
        "username": utilisateur.username,
        "nom": utilisateur.last_name or "",
        "prenom": utilisateur.first_name or "",
        "telephone": telephone or "",
        "roles": roles_de(utilisateur),
        "role": role,
        "tableau": tableau,
        "tableau_titre": TITRES_TABLEAUX.get(
            tableau, "Tableau de bord"
        ),
        "modules": modules_de(utilisateur),
        "superutilisateur": est_superutilisateur(utilisateur),
    }


def creer_roles():
    """Crée les groupes Django manquants."""

    for role in ROLES:
        Group.objects.get_or_create(name=role)
