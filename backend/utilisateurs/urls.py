from django.urls import path

from .views import (
    GestionUtilisateursView,
    ModificationUtilisateurView,
    MonProfilView,
    ProfilView,
)

urlpatterns = [
    # Profil complet : rôle, tableau de bord et modules autorisés
    path(
        'moi/',
        ProfilView.as_view(),
        name='profil-connecte'
    ),

    # Informations simples du compte connecté
    path(
        'utilisateurs/moi/',
        MonProfilView.as_view(),
        name='mon-profil'
    ),

    # Gestion des utilisateurs
    path(
        'utilisateurs/',
        GestionUtilisateursView.as_view(),
        name='gestion-utilisateurs'
    ),

    # Modification d'un utilisateur
    path(
        'utilisateurs/<int:pk>/',
        ModificationUtilisateurView.as_view(),
        name='modification-utilisateur'
    ),
]