from django.db import transaction, IntegrityError
from django.db.models import F, Sum
from django.utils import timezone
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.generics import ListAPIView, get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from utilisateurs.permissions import (
    PeutCreerTicket,
    PeutEncaisser,
    PeutDeclarerUrgence,
    permission_module
)
from utilisateurs.roles import MODULE_CAISSE
from .journal import journaliser
from .models import (
    Tarif,
    Ticket,
    Paiement,
    SessionCaisse,
    MouvementCaisse,
)
from .serializers import (
    PaiementSerializer,
    TarifSerializer,
    TicketSerializer,
    SessionCaisseSerializer,
    MouvementCaisseSerializer,
    MouvementOperationSerializer,
    ClotureCaisseSerializer,
)
import calendar
from .tarifs import age_en_annees, categorie_pour
from datetime import datetime, time
from io import BytesIO
from django.http import HttpResponse
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (
    SimpleDocTemplate,
    Paragraph,
    Spacer,
    Table,
    TableStyle
)
class TarifListe(ListAPIView):
    """RG04 : tarifs en vigueur."""

    queryset = Tarif.objects.filter(actif=True)

    serializer_class = TarifSerializer

    permission_classes = [
        IsAuthenticated,
        PeutCreerTicket
    ]


class TicketViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet
):
    """US12 Ã  US14 : gestion des tickets et paiements."""

    queryset = Ticket.objects.select_related(
        "tarif",
        "patient"
    ).prefetch_related("paiements").order_by("-date_creation")

    serializer_class = TicketSerializer

    permission_classes = [
        IsAuthenticated,
        PeutCreerTicket
    ]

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

        journaliser(
            self.request,
            action_journal,
            description
        )

    def get_permissions(self):

        if self.action == "payer":

            return [
                IsAuthenticated(),
                PeutEncaisser()
            ]

        if self.action == "create":

            urgence = str(
                self.request.data.get("urgence", False)
            ).lower() in ("true", "1", "yes")

            if urgence:

                return [
                    IsAuthenticated(),
                    PeutDeclarerUrgence()
                ]
        if self.action == "modifier":
            return [
                IsAuthenticated(),
                permission_module(MODULE_CAISSE)(),
            ]

        return super().get_permissions()

    @action(detail=True, methods=["post"])
    def payer(self, request, pk=None):
        """Enregistre le paiement et comptabilise les espÃ¨ces."""

        with transaction.atomic():

            ticket = get_object_or_404(
                Ticket.objects.select_for_update(),
                pk=pk
            )

            serializer = PaiementSerializer(
                data=request.data,
                context={"ticket": ticket}
            )

            serializer.is_valid(raise_exception=True)

            mode = serializer.validated_data.get(
                "mode",
                Paiement.Mode.ESPECES
            )

            session = None

            # Un paiement en espÃ¨ces doit Ãªtre rattachÃ©
            # Ã  une session de caisse ouverte.
            if mode == Paiement.Mode.ESPECES:

                session = get_object_or_404(
                    SessionCaisse.objects.select_for_update(),
                    statut=SessionCaisse.Statut.OUVERTE
                )

            paiement = serializer.save(
                ticket=ticket,
                recu_par=request.user
            )

            ticket.statut = Ticket.Statut.PAYE

            ticket.save(update_fields=["statut"])

            # Les espÃ¨ces deviennent automatiquement
            # une entrÃ©e dans la caisse.
            if session:

                MouvementCaisse.objects.create(
                    session=session,
                    type=MouvementCaisse.Type.ENTREE,
                    montant=paiement.montant,
                    motif=f"Paiement du ticket {ticket.numero}",
                    effectuePar=request.user,
                    paiement=paiement
                )

                SessionCaisse.objects.filter(
                    pk=session.pk
                ).update(
                    totalEntrees=F("totalEntrees") + paiement.montant,
                    soldeFinalTheorique=(
                        F("soldeFinalTheorique") + paiement.montant
                    )
                )

        journaliser(
            request,
            "PAIEMENT_TICKET",
            (
                f"Paiement de {paiement.montant} FCFA "
                f"({paiement.mode}) du ticket {ticket.numero}."
            )
        )

        if session:

            journaliser(
                request,
                "ENTREE_CAISSE",
                (
                    f"EntrÃ©e automatique de {paiement.montant} FCFA "
                    f"pour le paiement du ticket {ticket.numero}."
                )
            )

        ticket.refresh_from_db()

        return Response(
            TicketSerializer(ticket).data,
            status=status.HTTP_201_CREATED
        )
class SessionCaisseViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet
):
    """US15 et US16 : gestion des sessions de caisse."""

    queryset = SessionCaisse.objects.all()

    serializer_class = SessionCaisseSerializer

    permission_classes = [
        IsAuthenticated,
        permission_module(MODULE_CAISSE)
    ]

    def get_queryset(self):

        return SessionCaisse.objects.all().order_by(
            "-dateOuverture"
        )

    def create(self, request, *args, **kwargs):
        """US15 : ouverture d'une nouvelle session."""

        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        solde_initial = serializer.validated_data["soldeInitial"]

        try:

            with transaction.atomic():

                session_existante = SessionCaisse.objects.filter(
                    statut=SessionCaisse.Statut.OUVERTE
                ).exists()

                if session_existante:

                    raise ValidationError({
                        "session": (
                            "Une session de caisse est dÃ©jÃ  ouverte. "
                            "Veuillez la clÃ´turer avant d'en ouvrir une autre."
                        )
                    })

                session = serializer.save(
                    dateOuverture=timezone.now(),
                    dateCloture=None,
                    totalEntrees=0,
                    totalSorties=0,
                    soldeFinalTheorique=solde_initial,
                    soldeFinalReel=None,
                    ecart=None,
                    motifEcart="",
                    statut=SessionCaisse.Statut.OUVERTE
                )

        except IntegrityError:

            raise ValidationError({
                "session": (
                    "Une session de caisse vient d'Ãªtre ouverte "
                    "par un autre utilisateur."
                )
            })

        journaliser(
            request,
            "OUVERTURE_CAISSE",
            (
                f"Ouverture de la caisse avec un solde initial "
                f"de {session.soldeInitial} FCFA. "
                f"Session numÃ©ro {session.id}."
            )
        )

        return Response(
            self.get_serializer(session).data,
            status=status.HTTP_201_CREATED
        )

    @action(detail=True, methods=["post"])
    def entree(self, request, pk=None):
        """US16 : enregistre une entrÃ©e manuelle."""

        with transaction.atomic():

            session = get_object_or_404(
                SessionCaisse.objects.select_for_update(),
                pk=pk
            )

            if session.statut != SessionCaisse.Statut.OUVERTE:

                raise ValidationError(
                    "Impossible d'ajouter une entrÃ©e : la caisse est fermÃ©e."
                )

            serializer = MouvementOperationSerializer(
                data=request.data
            )

            serializer.is_valid(raise_exception=True)

            montant = serializer.validated_data["montant"]
            motif = serializer.validated_data["motif"]

            mouvement = MouvementCaisse.objects.create(
                session=session,
                type=MouvementCaisse.Type.ENTREE,
                montant=montant,
                motif=motif,
                effectuePar=request.user
            )

            SessionCaisse.objects.filter(
                pk=session.pk
            ).update(
                totalEntrees=F("totalEntrees") + montant,
                soldeFinalTheorique=F("soldeFinalTheorique") + montant
            )

        journaliser(
            request,
            "ENTREE_CAISSE",
            (
                f"EntrÃ©e de {montant} FCFA dans la session "
                f"{session.id}. Motif : {motif}."
            )
        )

        return Response(
            MouvementCaisseSerializer(mouvement).data,
            status=status.HTTP_201_CREATED
        )

    @action(detail=True, methods=["post"])
    def sortie(self, request, pk=None):
        """US16 : enregistre une sortie ou dÃ©pense."""

        with transaction.atomic():

            session = get_object_or_404(
                SessionCaisse.objects.select_for_update(),
                pk=pk
            )

            if session.statut != SessionCaisse.Statut.OUVERTE:

                raise ValidationError(
                    "Impossible d'ajouter une sortie : la caisse est fermÃ©e."
                )

            serializer = MouvementOperationSerializer(
                data=request.data
            )

            serializer.is_valid(raise_exception=True)

            montant = serializer.validated_data["montant"]
            motif = serializer.validated_data["motif"]

            solde_disponible = (
                session.soldeInitial
                + session.totalEntrees
                - session.totalSorties
            )

            if montant > solde_disponible:

                raise ValidationError({
                    "montant": (
                        f"Solde insuffisant. "
                        f"Solde disponible : {solde_disponible} FCFA."
                    )
                })

            mouvement = MouvementCaisse.objects.create(
                session=session,
                type=MouvementCaisse.Type.SORTIE,
                montant=montant,
                motif=motif,
                effectuePar=request.user
            )

            SessionCaisse.objects.filter(
                pk=session.pk
            ).update(
                totalSorties=F("totalSorties") + montant,
                soldeFinalTheorique=F("soldeFinalTheorique") - montant
            )

        journaliser(
            request,
            "SORTIE_CAISSE",
            (
                f"Sortie de {montant} FCFA de la session "
                f"{session.id}. Motif : {motif}."
            )
        )

        return Response(
            MouvementCaisseSerializer(mouvement).data,
            status=status.HTTP_201_CREATED
        )

    @action(detail=True, methods=["get"])
    def mouvements(self, request, pk=None):
        """US16 : consulte les mouvements d'une session."""

        session = self.get_object()

        mouvements = session.mouvements.select_related(
            "effectuePar",
            "paiement"
        ).all()

        serializer = MouvementCaisseSerializer(
            mouvements,
            many=True
        )

        return Response(serializer.data)

    @action(detail=True, methods=["post"])
    def cloturer(self, request, pk=None):
        """US16 : clÃ´ture une session de caisse."""

        with transaction.atomic():

            session = get_object_or_404(
                SessionCaisse.objects.select_for_update(),
                pk=pk
            )

            if session.statut != SessionCaisse.Statut.OUVERTE:

                raise ValidationError(
                    "Cette session de caisse est dÃ©jÃ  fermÃ©e."
                )

            serializer = ClotureCaisseSerializer(
                data=request.data
            )

            serializer.is_valid(raise_exception=True)

            solde_reel = serializer.validated_data["soldeFinalReel"]

            motif = (
                serializer.validated_data.get("motifEcart", "").strip()
            )

            solde_theorique = (
                session.soldeInitial
                + session.totalEntrees
                - session.totalSorties
            )

            ecart = solde_reel - solde_theorique

            if ecart != 0 and not motif:

                raise ValidationError({
                    "motifEcart": (
                        "Le motif de l'Ã©cart est obligatoire "
                        "lorsque le solde rÃ©el est diffÃ©rent du solde thÃ©orique."
                    )
                })

            session.soldeFinalTheorique = solde_theorique
            session.soldeFinalReel = solde_reel
            session.ecart = ecart
            session.motifEcart = motif
            session.dateCloture = timezone.now()
            session.statut = SessionCaisse.Statut.FERMEE

            session.save(
                update_fields=[
                    "soldeFinalTheorique",
                    "soldeFinalReel",
                    "ecart",
                    "motifEcart",
                    "dateCloture",
                    "statut"
                ]
            )

        journaliser(
            request,
            "CLOTURE_CAISSE",
            (
                f"ClÃ´ture de la session {session.id}. "
                f"Solde thÃ©orique : {solde_theorique} FCFA. "
                f"Solde rÃ©el : {solde_reel} FCFA. "
                f"Ã‰cart : {ecart} FCFA. "
                f"Motif : {motif or 'Aucun'}."
            )
        )

        return Response(
            self.get_serializer(session).data,
            status=status.HTTP_200_OK
        )
