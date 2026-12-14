from django.urls import path
from .views import (
    GestionUtilisateursView,
    ModificationUtilisateurView,
    MonProfilView,
)

urlpatterns = [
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

    path(
    'utilisateurs/moi/',
    MonProfilView.as_view(),
    name='mon-profil'
),

]