from rest_framework import generics
from rest_framework.permissions import IsAuthenticated

from utilisateurs.permissions import permission_module
from utilisateurs.roles import MODULE_PHARMACIE

from .models import Medicament, Fournisseur, Commande
from .serializers import (
    MedicamentSerializer,
    FournisseurSerializer,
    CommandeSerializer,
)


# ==========================================
# PERMISSIONS DU MODULE PHARMACIE
# ==========================================

PHARMACIE_PERMISSIONS = [
    IsAuthenticated,
    permission_module(MODULE_PHARMACIE),
]


# ==========================================
# GESTION DES MÉDICAMENTS
# US08
# ==========================================

class ListeCreerMedicamentView(generics.ListCreateAPIView):
    """
    Consulter et ajouter des médicaments au catalogue.
    """

    queryset = Medicament.objects.all().order_by("nom")
    serializer_class = MedicamentSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class DetailMedicamentView(generics.RetrieveUpdateAPIView):
    """
    Consulter ou modifier un médicament.
    """

    queryset = Medicament.objects.all()
    serializer_class = MedicamentSerializer
    permission_classes = PHARMACIE_PERMISSIONS


# ==========================================
# GESTION DES FOURNISSEURS
# US08
# ==========================================

class ListeCreerFournisseurView(generics.ListCreateAPIView):
    """
    Consulter et enregistrer les fournisseurs.
    """

    queryset = Fournisseur.objects.all().order_by("nom")
    serializer_class = FournisseurSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class DetailFournisseurView(generics.RetrieveUpdateAPIView):
    """
    Consulter ou modifier un fournisseur.
    """

    queryset = Fournisseur.objects.all()
    serializer_class = FournisseurSerializer
    permission_classes = PHARMACIE_PERMISSIONS


# ==========================================
# GESTION DES COMMANDES
# US08
# ==========================================

class ListeCreerCommandeView(generics.ListCreateAPIView):
    """
    Consulter les commandes et enregistrer une nouvelle commande.
    """

    queryset = Commande.objects.select_related(
        "fournisseur",
        "cree_par",
    ).prefetch_related(
        "lignes__medicament"
    ).order_by("-date_creation")

    serializer_class = CommandeSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class DetailCommandeView(generics.RetrieveAPIView):
    """
    Consulter les détails d'une commande.
    """

    queryset = Commande.objects.select_related(
        "fournisseur",
        "cree_par",
    ).prefetch_related(
        "lignes__medicament"
    )

    serializer_class = CommandeSerializer
    permission_classes = PHARMACIE_PERMISSIONS