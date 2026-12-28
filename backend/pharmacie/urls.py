from django.urls import path

from .views import (
    ListeCreerMedicamentView,
    DetailMedicamentView,
    ListeCreerFournisseurView,
    DetailFournisseurView,
    ListeCreerCommandeView,
    DetailCommandeView,
    ValiderCommandeView,
    ListeCreerReceptionView,
    ListeStockMedicamentView,
)

urlpatterns = [
    # Médicaments
    path(
        "pharmacie/medicaments/",
        ListeCreerMedicamentView.as_view(),
        name="liste-creer-medicaments",
    ),
    path(
        "pharmacie/medicaments/<int:pk>/",
        DetailMedicamentView.as_view(),
        name="detail-medicament",
    ),

    # Fournisseurs
    path(
        "pharmacie/fournisseurs/",
        ListeCreerFournisseurView.as_view(),
        name="liste-creer-fournisseurs",
    ),
    path(
        "pharmacie/fournisseurs/<int:pk>/",
        DetailFournisseurView.as_view(),
        name="detail-fournisseur",
    ),

    # Commandes
    path(
        "pharmacie/commandes/",
        ListeCreerCommandeView.as_view(),
        name="liste-creer-commandes",
    ),
    path(
        "pharmacie/commandes/<int:pk>/",
        DetailCommandeView.as_view(),
        name="detail-commande",
    ),
    path(
        "pharmacie/commandes/<int:pk>/valider/",
        ValiderCommandeView.as_view(),
        name="valider-commande",
    ),

    # Réceptions - US09
    path(
        "pharmacie/receptions/",
        ListeCreerReceptionView.as_view(),
        name="liste-creer-receptions",
    ),

    # Stock - US09
    path(
        "pharmacie/stock/",
        ListeStockMedicamentView.as_view(),
        name="liste-stock-medicaments",
    ),
]
