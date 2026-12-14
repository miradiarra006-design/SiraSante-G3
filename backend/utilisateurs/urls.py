from django.urls import path

from .views import (
    GestionUtilisateursView,
    ModificationUtilisateurView,
    ProfilView,
)

urlpatterns = [
    # Profil et rôle du compte connecté (utilisé à la connexion)
    path(
        'moi/',
        ProfilView.as_view(),
        name='profil-connecte'
    ),

    path(
        'utilisateurs/',
        GestionUtilisateursView.as_view(),
        name='gestion-utilisateurs'
    ),

    path(
        'utilisateurs/<int:pk>/',
        ModificationUtilisateurView.as_view(),
        name='modification-utilisateur'
    ),
]
