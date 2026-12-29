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
    PrelevementFEFOView,
    ListeCreerDelivranceView,
    DetailDelivranceView,
)


urlpatterns = [
    # ==========================================
    # MÉDICAMENTS - US08
    # ==========================================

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

    # ==========================================
    # FOURNISSEURS - US08
    # ==========================================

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

    # ==========================================
    # COMMANDES - US08
    # ==========================================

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

    # ==========================================
    # RÉCEPTIONS - US09
    # ==========================================

    path(
        "pharmacie/receptions/",
        ListeCreerReceptionView.as_view(),
        name="liste-creer-receptions",
    ),

    # ==========================================
    # STOCK - US09
    # ==========================================

    path(
        "pharmacie/stock/",
        ListeStockMedicamentView.as_view(),
        name="liste-stock-medicaments",
    ),

    # ==========================================
    # PRÉLÈVEMENT FEFO - US10
    # ==========================================

    path(
        "pharmacie/prelevements/",
        PrelevementFEFOView.as_view(),
        name="prelevement-fefo",
    ),

    # ==========================================
    # DELIVRANCES DE MEDICAMENTS - US11
    # ==========================================

    path(
        "pharmacie/delivrances/",
        ListeCreerDelivranceView.as_view(),
        name="liste-creer-delivrances",
    ),

    path(
        "pharmacie/delivrances/<int:pk>/",
        DetailDelivranceView.as_view(),
        name="detail-delivrance",
    ),
]