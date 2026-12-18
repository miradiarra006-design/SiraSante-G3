from django.db import transaction
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.generics import ListAPIView, get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from utilisateurs.permissions import PeutCreerTicket, PeutEncaisser
from .journal import journaliser
from .models import Tarif, Ticket
from .serializers import PaiementSerializer, TarifSerializer, TicketSerializer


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

    def get_permissions(self):
        if self.action == "payer":
            return [IsAuthenticated(), PeutEncaisser()]
        return super().get_permissions()

    @action(detail=True, methods=["post"])
    def payer(self, request, pk=None):
        """US13 : enregistre le paiement d'un ticket (espèces) et le passe à « Payé »."""
        with transaction.atomic():
            ticket = get_object_or_404(Ticket.objects.select_for_update(), pk=pk)
            serializer = PaiementSerializer(data=request.data, context={"ticket": ticket})
            serializer.is_valid(raise_exception=True)
            paiement = serializer.save(ticket=ticket, recu_par=request.user)
            ticket.statut = Ticket.Statut.PAYE
            ticket.save(update_fields=["statut"])
        journaliser(request, "PAIEMENT_TICKET",
                    f"Paiement de {paiement.montant} FCFA ({paiement.mode}) du ticket {ticket.numero}.")
        return Response(TicketSerializer(ticket).data, status=status.HTTP_201_CREATED)
