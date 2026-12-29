from rest_framework import generics, serializers, status
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView
from rest_framework.response import Response

from utilisateurs.permissions import permission_module
from utilisateurs.roles import MODULE_PHARMACIE
from django.db import transaction
from django.shortcuts import get_object_or_404

from audit.models import JournalAudit

from .models import (
    Medicament,
    Fournisseur,
    Commande,
    ReceptionCommande,
    StockMedicament,
    Delivrance,
)

from .serializers import (
    MedicamentSerializer,
    FournisseurSerializer,
    CommandeSerializer,
    ReceptionCommandeSerializer,
    DelivranceSerializer,
)

from .services import prelever_stock_fefo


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
    """Consulter et ajouter des médicaments au catalogue."""

    queryset = Medicament.objects.all().order_by("nom")
    serializer_class = MedicamentSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class DetailMedicamentView(generics.RetrieveUpdateAPIView):
    """Consulter ou modifier un médicament."""

    queryset = Medicament.objects.all()
    serializer_class = MedicamentSerializer
    permission_classes = PHARMACIE_PERMISSIONS


# ==========================================
# GESTION DES FOURNISSEURS
# US08
# ==========================================

class ListeCreerFournisseurView(generics.ListCreateAPIView):
    """Consulter et enregistrer les fournisseurs."""

    queryset = Fournisseur.objects.all().order_by("nom")
    serializer_class = FournisseurSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class DetailFournisseurView(generics.RetrieveUpdateAPIView):
    """Consulter ou modifier un fournisseur."""

    queryset = Fournisseur.objects.all()
    serializer_class = FournisseurSerializer
    permission_classes = PHARMACIE_PERMISSIONS


# ==========================================
# GESTION DES COMMANDES
# US08
# ==========================================

class ListeCreerCommandeView(generics.ListCreateAPIView):
    """Consulter les commandes et enregistrer une nouvelle commande."""

    queryset = Commande.objects.select_related(
        "fournisseur",
        "cree_par",
    ).prefetch_related(
        "lignes__medicament"
    ).order_by("-date_creation")

    serializer_class = CommandeSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class DetailCommandeView(generics.RetrieveAPIView):
    """Consulter les détails d'une commande."""

    queryset = Commande.objects.select_related(
        "fournisseur",
        "cree_par",
    ).prefetch_related(
        "lignes__medicament"
    )

    serializer_class = CommandeSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class ValiderCommandeView(APIView):
    """Valider une commande brouillon et l'envoyer au fournisseur."""

    permission_classes = PHARMACIE_PERMISSIONS

    @transaction.atomic
    def post(self, request, pk):
        commande = get_object_or_404(
            Commande.objects.select_for_update(),
            pk=pk,
        )

        if commande.statut != Commande.Statut.BROUILLON:
            return Response(
                {
                    "detail": "Seules les commandes brouillon peuvent être validées."
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        if not commande.lignes.exists():
            return Response(
                {
                    "detail": "Impossible de valider une commande sans médicament."
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        commande.statut = Commande.Statut.ENVOYEE
        commande.save(update_fields=["statut"])

        JournalAudit.objects.create(
            utilisateur=request.user,
            action="VALIDATION_COMMANDE",
            description=(
                f"La commande {commande.numero} "
                f"a été validée et envoyée au fournisseur."
            ),
            adresse_ip=request.META.get("REMOTE_ADDR"),
        )

        return Response(
            {
                "message": "Commande validée et envoyée avec succès.",
                "commande": CommandeSerializer(commande).data,
            },
            status=status.HTTP_200_OK,
        )

# ==========================================
# RÉCEPTION DES COMMANDES
# US09
# ==========================================

class ListeCreerReceptionView(generics.ListCreateAPIView):
    """Consulter et enregistrer les réceptions de commandes."""

    queryset = ReceptionCommande.objects.select_related(
        "commande",
        "receptionnee_par",
    ).prefetch_related(
        "lignes__ligne_commande__medicament"
    ).order_by("-date_reception")

    serializer_class = ReceptionCommandeSerializer
    permission_classes = PHARMACIE_PERMISSIONS


# ==========================================
# CONSULTATION DU STOCK
# US09
# ==========================================

class StockMedicamentSerializer(serializers.ModelSerializer):
    medicament_nom = serializers.CharField(
        source="medicament.nom",
        read_only=True,
    )

    medicament_code = serializers.CharField(
        source="medicament.code",
        read_only=True,
    )

    medicament_unite = serializers.CharField(
        source="medicament.unite",
        read_only=True,
    )

    class Meta:
        model = StockMedicament
        fields = [
            "id",
            "medicament",
            "medicament_nom",
            "medicament_code",
            "medicament_unite",
            "quantite",
            "date_modification",
        ]


class ListeStockMedicamentView(generics.ListAPIView):
    """Consulter les quantités disponibles en stock."""

    queryset = StockMedicament.objects.select_related(
        "medicament"
    ).order_by("medicament__nom")

    serializer_class = StockMedicamentSerializer
    permission_classes = PHARMACIE_PERMISSIONS


# ==========================================
# PRÉLÈVEMENT FEFO
# US10
# ==========================================

class PrelevementFEFOSerializer(serializers.Serializer):
    """Valider les données nécessaires au prélèvement FEFO."""

    medicament_id = serializers.IntegerField(min_value=1)
    quantite = serializers.IntegerField(min_value=1)


class PrelevementFEFOView(APIView):
    """Prélever des médicaments selon la règle FEFO."""

    permission_classes = PHARMACIE_PERMISSIONS

    def post(self, request):
        serializer = PrelevementFEFOSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        medicament_id = serializer.validated_data["medicament_id"]
        quantite = serializer.validated_data["quantite"]

        lots_preleves = prelever_stock_fefo(
            medicament_id=medicament_id,
            quantite=quantite,
        )

        return Response(
            {
                "message": "Prélèvement effectué avec succès.",
                "medicament_id": medicament_id,
                "quantite_prelevee": quantite,
                "lots_preleves": [
                    {
                        **lot,
                        "date_peremption": (
                            lot["date_peremption"].isoformat()
                        ),
                    }
                    for lot in lots_preleves
                ],
            },
            status=status.HTTP_200_OK,
        )

# ==========================================
# DELIVRANCES DE MEDICAMENTS
# US11
# ==========================================

class ListeCreerDelivranceView(generics.ListCreateAPIView):
    queryset = Delivrance.objects.select_related(
        "patient",
        "prescription",
        "delivre_par",
    ).prefetch_related(
        "lignes__medicament",
        "lignes__lots__lot",
    ).order_by("-date_delivrance")

    serializer_class = DelivranceSerializer
    permission_classes = PHARMACIE_PERMISSIONS


class DetailDelivranceView(generics.RetrieveAPIView):
    queryset = Delivrance.objects.select_related(
        "patient",
        "prescription",
        "delivre_par",
    ).prefetch_related(
        "lignes__medicament",
        "lignes__lots__lot",
    )

    serializer_class = DelivranceSerializer
    permission_classes = PHARMACIE_PERMISSIONS