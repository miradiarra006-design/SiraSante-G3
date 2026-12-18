from rest_framework import mixins, viewsets
from rest_framework.generics import ListAPIView
from rest_framework.permissions import IsAuthenticated

from utilisateurs.permissions import PeutCreerTicket
from .journal import journaliser
from .models import Tarif, Ticket
from .serializers import TarifSerializer, TicketSerializer


class TarifListe(ListAPIView):
    """RG04 : tarifs en vigueur."""

    queryset = Tarif.objects.filter(actif=True)
    serializer_class = TarifSerializer
    permission_classes = [IsAuthenticated, PeutCreerTicket]


class TicketViewSet(mixins.CreateModelMixin, mixins.ListModelMixin,
                    mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """US12 : créer un ticket pour un patient, avec le tarif correspondant au service."""

    queryset = Ticket.objects.select_related("tarif", "patient").order_by("-date_creation")
    serializer_class = TicketSerializer
    permission_classes = [IsAuthenticated, PeutCreerTicket]

    def get_queryset(self):
        qs = super().get_queryset()
        patient = self.request.query_params.get("patient")
        statut = self.request.query_params.get("statut")
        if patient:
            qs = qs.filter(patient_id=patient)
        if statut:
            qs = qs.filter(statut=statut)
        return qs

    def perform_create(self, serializer):
        ticket = serializer.save()
        journaliser(self.request, "CREATION_TICKET",
                    f"Ticket {ticket.numero} de {ticket.montant_applique} FCFA pour le patient {ticket.patient.numero_dossier}.")
