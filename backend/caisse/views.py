from django.db import transaction
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.fields import BooleanField
from rest_framework.generics import ListAPIView, get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from utilisateurs.permissions import PeutCreerTicket, PeutDeclarerUrgence, PeutEncaisser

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
    """US12 à US14 : gestion des tickets et paiements."""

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

        if ticket.urgence:
            action_journal = "CREATION_TICKET_URGENCE"
            description = (
                f"Ticket urgent {ticket.numero} de "
                f"{ticket.montant_applique} FCFA pour le patient "
                f"{ticket.patient.numero_dossier}."
            )
        else:
            action_journal = "CREATION_TICKET"
            description = (
                f"Ticket {ticket.numero} de "
                f"{ticket.montant_applique} FCFA pour le patient "
                f"{ticket.patient.numero_dossier}."
            )

        journaliser(self.request, action_journal, description)

    def get_permissions(self):
        if self.action == "payer":
            return [IsAuthenticated(), PeutEncaisser()]

        if self.action == "create":
            # Même interprétation que DRF (true, 1, on, t, y, yes…) pour
            # empêcher qu'une autre écriture de « vrai » contourne la
            # permission réservée au médecin.
            try:
                urgence = BooleanField().to_internal_value(
                    self.request.data.get("urgence", False)
                )
            except ValidationError:
                urgence = False

            if urgence:
                return [IsAuthenticated(), PeutDeclarerUrgence()]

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
